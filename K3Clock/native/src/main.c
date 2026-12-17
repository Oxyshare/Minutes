#include "clock.h"
#include "powerlog.h"
#include <errno.h>
#include <fcntl.h>
#include <ctype.h>
#include <stdlib.h>
#include <linux/fb.h>
#include <linux/input.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <unistd.h>

#define UPDATE_AREA 18141
typedef struct { Rect rect; int full; void *buffer; } Update;
#ifdef __arm__
_Static_assert(sizeof(struct input_event)==16 && sizeof(Update)==24,"K3 ABI");
#endif

static volatile sig_atomic_t stopping;
static void stop(int sig) { stopping=sig; }
static struct pollfd keys[16];
static int nkeys, display=-1, stride;
static uint8_t *fb, saved[PIXELS/2], pixels[PIXELS];
static const Rect whole={0,0,WIDTH,HEIGHT};

static bool has_key(const unsigned char *mask,int key) {
    return mask[key/8] & (1u<<(key%8));
}

static bool inputs(void) {
    bool exit_key=false, navigation=false, letters=false;
    for (int i=0;i<16;i++) {
        char path[40];
        snprintf(path,sizeof path,"/dev/input/event%d",i);
        int fd=open(path,O_RDONLY|O_NONBLOCK);
        if (fd<0) continue;
        unsigned char mask[KEY_MAX/8+1]={0};
        if (ioctl(fd,EVIOCGBIT(EV_KEY,sizeof mask),mask)<0 ||
            !(has_key(mask,KEY_Q) || has_key(mask,KEY_BACK) ||
              has_key(mask,KEY_UP) || has_key(mask,194))) {
            close(fd);
            continue;
        }
        keys[nkeys++]=(struct pollfd){.fd=fd,.events=POLLIN};
        exit_key|=has_key(mask,KEY_Q) || has_key(mask,KEY_BACK);
        navigation|=has_key(mask,KEY_UP) && has_key(mask,KEY_DOWN) &&
                    has_key(mask,KEY_LEFT) && has_key(mask,KEY_RIGHT);
        letters|=has_key(mask,KEY_T) && has_key(mask,KEY_R);
        printf("input %s: Q=%d Back=%d Up=%d Press=%d T=%d\n",path,
               has_key(mask,KEY_Q),has_key(mask,KEY_BACK),has_key(mask,KEY_UP),
               has_key(mask,194)||has_key(mask,KEY_ENTER),has_key(mask,KEY_T));
    }
    return exit_key && navigation && letters;
}

static bool hardware(bool probe) {
    char id[5]={0};
    FILE *f=fopen("/proc/usid","r");
    if (f) { size_t n=fread(id,1,4,f); fclose(f); if (n!=4) id[0]=0; }
    if ((id[0]!='B' && id[0]!='9') ||
        (strcmp(id+2,"06") && strcmp(id+2,"08") && strcmp(id+2,"0A"))) {
        fprintf(stderr,"Kindle 3 model not detected\n");
        return false;
    }
    struct fb_fix_screeninfo fix={0};
    struct fb_var_screeninfo var={0};
    display=open("/dev/fb0",probe?O_RDONLY:O_RDWR);
    if (display<0 || ioctl(display,FBIOGET_FSCREENINFO,&fix)<0 ||
        ioctl(display,FBIOGET_VSCREENINFO,&var)<0) { perror("fb0"); return false; }
    printf("Kindle3 %.16s %ux%u %u bpp stride=%u offset=%u,%u\n",fix.id,
           var.xres,var.yres,var.bits_per_pixel,fix.line_length,var.xoffset,var.yoffset);
    if (fix.type!=FB_TYPE_PACKED_PIXELS || strncmp(fix.id,"eink_fb",7) || var.xres!=WIDTH || var.yres!=HEIGHT ||
        var.bits_per_pixel!=4 || var.xoffset || var.yoffset ||
        fix.line_length<WIDTH/2 || fix.line_length>4096 ||
        fix.smem_len<fix.line_length*HEIGHT) {
        fprintf(stderr,"Unsupported framebuffer. Select portrait first.\n");
        return false;
    }
    stride=fix.line_length;
    if (!inputs()) { fprintf(stderr,"Required keys missing\n"); return false; }
    if (probe) return true;
    for (int i=0;i<nkeys;i++)
        if (ioctl(keys[i].fd,EVIOCGRAB,1)<0) { perror("EVIOCGRAB"); return false; }
    uint8_t *map=mmap(NULL,stride*HEIGHT,PROT_READ|PROT_WRITE,MAP_SHARED,display,0);
    if (map==MAP_FAILED) { perror("mmap"); return false; }
    fb=map;
    for (int y=0;y<HEIGHT;y++) memcpy(saved+y*WIDTH/2,fb+y*stride,WIDTH/2);
    return true;
}

static bool refresh(Rect rect,bool full) {
    Update u={full?whole:rect,full,NULL};
    if (ioctl(display,UPDATE_AREA,&u)>=0) return true;
    perror("einkfb update");
    return false;
}

static int capacity(FILE *f) {
    char line[48], *end;
    if (!fgets(line,sizeof line,f) || (!strchr(line,'\n') && !feof(f))) return -1;
    long n=strtol(line,&end,10);
    if (end==line || n<0 || n>100) return -1;
    while (isspace((unsigned char)*end)) end++;
    if (*end=='%') end++;
    while (isspace((unsigned char)*end)) end++;
    return *end ? -1 : (int)n;
}

static int battery(void) {
    FILE *f=fopen("/sys/devices/system/luigi_battery/luigi_battery0/battery_capacity","r");
    if (f) {
        int n=capacity(f);
        fclose(f);
        if (n>=0) return n;
    }
    // Some firmware exposes only the stock gauge utility.
    f=popen("gasgauge-info -c 2>/dev/null","r");
    if (!f) return -1;
    int n=capacity(f);
    return pclose(f)==0 ? n : -1;
}

static double seconds(clockid_t id) {
    struct timespec t;
    if (clock_gettime(id,&t)<0) { perror("clock_gettime"); return -1; }
    return t.tv_sec+t.tv_nsec*1e-9;
}

static int event_loop_run(PowerLog *log) {
    Clock c={0};
    bool invalid=!load_settings(&c.cfg), repaint=true, full=true;
    // KUAL can finish painting its title after our first einkfb update.
    // Verify the retained page briefly, without delaying input or a minute tick.
    static const int startup_checks[]={1,3,6,10};
    const size_t count=sizeof startup_checks/sizeof *startup_checks;
    size_t next=0;
    double started=-1;
    time_t painted=-1;
    struct tm previous={0};
    while (!stopping) {
        double raw=seconds(CLOCK_REALTIME), mono=seconds(CLOCK_MONOTONIC);
        if (raw<0 || mono<0) return 1;
        if (sample(&c,raw,mono)) repaint=full=true;
        if (invalid) {
            keypress(&c,KEY_B,raw,mono);
            c.notice="invalid";
            invalid=false;
        }
        if (c.dirty) {
            if (!save_settings(&c.cfg)) {
                c.page=STATUS;
                c.snapshot=corrected(&c.cfg,raw);
                c.until=mono+15;
                c.notice="failed";
                fprintf(stderr,"Could not save settings\n");
            }
            c.dirty=false;
        }
        time_t stamp=(time_t)corrected(&c.cfg,raw);
        struct tm now;
        if (!localtime_r(&stamp,&now) || now.tm_year<70 || now.tm_year>8099) return 1;
        if (c.page==FACE && stamp/60!=painted) {
            repaint=true;
            full|=now.tm_hour!=previous.tm_hour || now.tm_yday!=previous.tm_yday ||
                  now.tm_year!=previous.tm_year || now.tm_isdst!=previous.tm_isdst;
        }
        if (started<0) started=mono;
        bool verify=false, resubmit=false;
        while (next<count && mono>=started+startup_checks[next]) {
            verify=true;
            // Once, also cover a late panel update that left no trace in fb0.
            if (startup_checks[next]==3) resubmit=true;
            next++;
        }
        if (repaint || verify) {
            if (repaint) {
                if (c.page==FACE || c.page==STATUS) c.battery=battery();
                draw(&c,&now,pixels);
            }
            Rect rect=whole;
            bool changed=pack(fb,stride,pixels,c.cfg.turn,&rect);
            if (!repaint && changed) {
                printf("Restoring overwritten screen at +%.2f s\n",mono-started);
                full=true;
            }
            bool update=full || changed || resubmit;
            if (resubmit) rect=whole;
            if (update && !refresh(rect,full)) return 1;
            // Record after the display request, never on the path to a minute change.
            if (update) powerlog_refresh(log,full,rect);
            if (repaint && (c.page==FACE || c.page==STATUS))
                powerlog_sample(log,raw,mono,&c);
            previous=now;
            painted=stamp/60;
            repaint=full=false;
            // Sample again after a slow E Ink ioctl, before computing the wait.
            continue;
        }
        int delay=c.page==FACE ? wait_ms(&c.cfg,raw) : (int)((c.until-mono)*1000)+1;
        if (next<count) {
            int check_ms=(int)((started+startup_checks[next]-mono)*1000)+1;
            if (check_ms<delay) delay=check_ms;
        }
        int n=poll(keys,nkeys,delay);
        if (n<0) { if (errno==EINTR) continue; perror("poll"); return 1; }
        if (!n) continue;
        for (int i=0;i<nkeys;i++) {
            if (keys[i].revents&(POLLERR|POLLHUP|POLLNVAL)) return 1;
            if (!(keys[i].revents&POLLIN)) continue;
            struct input_event ev;
            ssize_t bytes=read(keys[i].fd,&ev,sizeof ev);
            if (bytes<0 && (errno==EAGAIN || errno==EINTR)) continue;
            if (bytes!=sizeof ev) return 1;
            if (ev.type!=EV_KEY || ev.value!=1) continue;
            raw=seconds(CLOCK_REALTIME);
            mono=seconds(CLOCK_MONOTONIC);
            if (raw<0 || mono<0) return 1;
            repaint=true;
            if (sample(&c,raw,mono)) { full=true; break; }
            double when=ev.input_event_sec+ev.input_event_usec*1e-6;
            if (when>raw || when<raw-2) when=raw;
            Page before=c.page;
            if (!keypress(&c,ev.code,when,mono)) return 0;
            full=before!=c.page || c.page==FACE;
            break;
        }
    }
    return 0;
}

static int run(void) {
    const char *policy=getenv("K3CLOCK_POLICY");
    PowerLog log={.system_sleep=policy && !strcmp(policy,"system")};
    int rc=event_loop_run(&log);
    powerlog_finish(&log);
    return rc;
}

int main(int argc,char **argv) {
    bool probe=argc==2 && !strcmp(argv[1],"--probe");
    if (!probe && (argc!=2 || strcmp(argv[1],"--run"))) {
        fprintf(stderr,"K3Clock v" K3_VERSION ": --probe or use the KUAL launcher\n");
        return 2;
    }
    signal(SIGTERM,stop);
    signal(SIGINT,stop);
    signal(SIGHUP,stop);
    time_t now=time(NULL);
    setvbuf(stdout,NULL,_IOLBF,0);
    printf("K3Clock v" K3_VERSION " local time %s",ctime(&now));
    if (seconds(CLOCK_REALTIME)<0 || seconds(CLOCK_MONOTONIC)<0) return 1;
    int rc=1;
    if (hardware(probe)) {
        puts("Hardware checks passed");
        rc=probe?0:run();
    }
    if (fb) {
        for (int y=0;y<HEIGHT;y++) memcpy(fb+y*stride,saved+y*WIDTH/2,WIDTH/2);
        if (!refresh(whole,true)) rc=1;
        munmap(fb,stride*HEIGHT);
    }
    for (int i=0;i<nkeys;i++) close(keys[i].fd);
    if (display>=0) close(display);
    return rc;
}
