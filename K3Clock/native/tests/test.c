#ifdef NDEBUG
#error Tests require assertions
#endif
#include <assert.h>
#include <math.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>
#include <time.h>
#include <linux/input.h>
#include <poll.h>
#include <sys/ioctl.h>
#include <unistd.h>

static int fake_time(clockid_t id,struct timespec *t);
static int fake_poll(struct pollfd *fds,nfds_t n,int wait);
static int fake_ioctl(int fd,unsigned long request,void *arg);
static ssize_t fake_read(int fd,void *buf,size_t size);
static const char *level="78", *fallback;
static int battery_reads, fallback_reads, command_status;

static FILE *reading(const char *s) {
    if (!s) return NULL;
    FILE *f=tmpfile();
    assert(f);
    fputs(s,f);
    rewind(f);
    return f;
}
static FILE *fake_fopen(const char *path,const char *mode) {
    assert(strstr(path,"/luigi_battery0/battery_capacity") && !strcmp(mode,"r"));
    battery_reads++;
    return reading(level);
}
static FILE *fake_popen(const char *cmd,const char *mode) {
    assert(!strcmp(cmd,"gasgauge-info -c 2>/dev/null") && !strcmp(mode,"r"));
    fallback_reads++;
    return reading(fallback);
}
static int fake_pclose(FILE *f) { fclose(f); return command_status; }
#define fopen fake_fopen
#define popen fake_popen
#define pclose fake_pclose
#define clock_gettime fake_time
#define poll fake_poll
#define ioctl(fd,req,arg) fake_ioctl(fd,req,(void *)(arg))
#define read fake_read
#define main device_main
#include "../src/main.c"
#undef main
#undef fopen
#undef popen
#undef pclose
#undef clock_gettime
#undef poll
#undef ioctl
#undef read

static uint8_t memory[320*HEIGHT],before[320*HEIGHT];
static double realtime;
static int refreshes,steps,full_count,partial_count;
static bool fail_display, inject, editor, near_minute;
static int panel_updates;
static double origin;
static int next_key=KEY_BACK;

static int fake_time(clockid_t id,struct timespec *t) {
    assert(id==CLOCK_REALTIME || id==CLOCK_MONOTONIC);
    t->tv_sec=(time_t)realtime;
    t->tv_nsec=(long)((realtime-t->tv_sec)*1e9);
    return 0;
}

static int fake_ioctl(int fd,unsigned long request,void *arg) {
    assert(fd==display && request==UPDATE_AREA);
    Update *u=arg;
    Rect r=u->rect;
    assert(!u->buffer && r.x1>=0 && r.y1>=0 && r.x2<=600 && r.y2<=800);
    if (fail_display) { errno=EIO; return -1; }
    if (u->full) {
        full_count++;
        assert(r.x1==0 && r.y1==0 && r.x2==600 && r.y2==800);
    } else if (r.x2-r.x1==600 && r.y2-r.y1==800) {
        assert(realtime-origin>=3 && realtime-origin<3.01);
        panel_updates++;
    } else {
        partial_count++;
        assert(r.x2-r.x1<600);
    }
    refreshes++;
    realtime+=.313; // rendering/driver latency must not accumulate
    return 0;
}

static int fake_poll(struct pollfd *fds,nfds_t n,int wait) {
    assert(n==1 && wait>0 && wait<=(editor?120001:60000));
    steps++;
    if (near_minute) {
        if (steps==1) {
            assert(wait==187 || wait==188);
            realtime+=wait/1000.0;
            return 0;
        }
        assert(steps==2 && partial_count==1 && wait<=188);
        fds[0].revents=POLLIN;
        return 1;
    }
    if (editor) {
        if (steps==1) {
            assert(wait>=680 && wait<=690);
            realtime+=.1;
            next_key=KEY_T;
            fds[0].revents=POLLIN;
            return 1;
        }
        if (steps==2) memcpy(before,memory,sizeof memory);
        if (steps<=5) {
            if (steps==2) memset(memory+130*stride,0xff,300);
            else assert(!memcmp(before,memory,sizeof memory));
            realtime+=wait/1000.0;
            return 0;
        }
        if (steps==6) {
            assert(wait>109000 && wait<=111000);
            assert(!memcmp(before,memory,sizeof memory));
        } else {
            assert(steps==7);
            next_key=KEY_BACK;
            fds[0].revents=POLLIN;
            return 1;
        }
        realtime+=wait/1000.0;
        return 0;
    }
    if (steps==1) {
        assert(wait>=680 && wait<=690);
        memcpy(before,memory,sizeof memory);
        realtime+=.1; // early return
        return 0;
    }
    if (steps<=5) {
        const int times[]={0,0,1,3,6,10};
        assert(!memcmp(before,memory,sizeof memory));
        realtime+=wait/1000.0;
        assert(fabs(realtime-origin-times[steps])<.0011);
        if (inject && steps!=3) {
            // KUAL paints a white band with a dark rule over the clock.
            for (int y=135;y<205;y++) memset(memory+y*stride,y==182?255:0,300);
            assert(memcmp(before,memory,sizeof memory));
        }
        return 0;
    }
    if (steps==6) {
        assert(!memcmp(before,memory,sizeof memory));
        assert(battery_reads==1);
        level="77%";
    }
    if (steps==68) { fds[0].revents=POLLIN; return 1; }
    assert(steps<68);
    realtime+=wait/1000.0;
    double phase=fmod(realtime,60);
    assert(phase<.0011 || phase>59.999999);
    return 0;
}

static ssize_t fake_read(int fd,void *buf,size_t size) {
    assert(fd==keys[0].fd && size==sizeof(struct input_event));
    *(struct input_event *)buf=(struct input_event){.type=EV_KEY,.value=1,.code=next_key};
    return size;
}

static time_t local(int y,int m,int d,int h,int min,int sec) {
    struct tm t={.tm_year=y-1900,.tm_mon=m-1,.tm_mday=d,.tm_hour=h,.tm_min=min,.tm_sec=sec,.tm_isdst=-1};
    return mktime(&t);
}

static void event_loop(void) {
    assert(save_settings(&(Settings){0}));
    fb=memory;
    stride=320;
    nkeys=1;
    for (int trial=0;trial<3;trial++) {
        inject=trial==1;
        editor=trial==2;
        level="78";
        battery_reads=refreshes=steps=full_count=partial_count=panel_updates=0;
        origin=realtime=local(2026,12,31,22,58,36)+.786;
        assert(run()==0 && panel_updates==1);
        if (editor) {
            assert(battery_reads==2 && full_count==4);
        } else {
            assert(battery_reads==63 && full_count==(inject?6:3) && partial_count==60);
            assert(fabs(realtime-local(2027,1,1,0,0,0)-.313)<.0011);
        }
    }
    puts("Startup: clean, 3 delayed overlays, panel resubmit, early T and editor timeout OK");
    near_minute=true;
    editor=false;
    steps=full_count=partial_count=0;
    origin=realtime=local(2026,12,16,15,10,59)+.5;
    assert(run()==0 && full_count==1 && partial_count==1);
    assert(fabs(realtime-origin-.813)<.0011);
    fail_display=true;
    assert(run()==1);
    puts("poll loop: early callback, 313 ms rendering, 62 transitions across New Year, exit and failed ioctl OK");
}

static void timing(void) {
    double start=local(2026,12,31,23,59,23)+.786;
    int rates[]={-600,-20,0,20,600};
    for (int i=0;i<5;i++) {
        Settings cfg={.rate=rates[i],.base=start,.offset=-1.5};
        for (int j=0;j<1440;j++) {
            double raw=start+60*j, target=(floor(corrected(&cfg,raw)/60)+1)*60;
            int wait=wait_ms(&cfg,raw);
            double err=corrected(&cfg,raw+wait/1000.0)-target;
            assert(wait>0 && err>=-.000001 && err<.001002);
        }
    }
    Clock c={0};
    assert(wait_ms(&c.cfg,start)==36214);
    keypress(&c,KEY_T,start,1);
    assert(c.edit.value[0]==0 && c.edit.value[1]==0);
    keypress(&c,KEY_A,start,1);
    assert(c.page==EDIT && !strcmp(c.notice,"short"));
    keypress(&c,KEY_LEFT,start,2);
    keypress(&c,191,start,3);
    keypress(&c,104,start,4);
    keypress(&c,194,start+34,35);
    assert(c.cfg.anchor && c.cfg.rate==20 && fabs(c.cfg.offset-2.214)<.000001);
    double ref=start+34;
    keypress(&c,KEY_T,ref+24,59);
    keypress(&c,KEY_A,ref+25,60);
    assert(!strcmp(c.notice,"short") && c.page==EDIT);
    keypress(&c,KEY_BACK,ref+26,61);
    assert(save_settings(&c.cfg));
    Settings saved_cfg;
    assert(load_settings(&saved_cfg) && saved_cfg.rate==20 && saved_cfg.base==ref);
    for (int sign=-1;sign<=1;sign+=2) {
        c=(Clock){.cfg=saved_cfg};
        double next=ref+7*DAY-sign*14;
        keypress(&c,KEY_T,next-35,1);
        c.edit.value[0]=c.edit.value[1]=c.edit.value[2]=0;
        keypress(&c,KEY_A,next,36);
        assert(c.page==STATUS && c.cfg.rate==sign*20 && c.cfg.anchor);
        assert(corrected(&c.cfg,next)==local(2027,1,8,0,0,0));
        // A second, independent week with the same oscillator error.
        double future=corrected(&c.cfg,next+7*DAY-sign*14);
        assert(fabs(future-local(2027,1,15,0,0,0))<.001);
    }
    keypress(&c,KEY_B,ref,40);
    keypress(&c,KEY_T,c.cfg.base+DAY,41);
    c.edit.value[0]=6;
    keypress(&c,KEY_A,c.cfg.base+DAY,42);
    assert(c.page==EDIT && !strcmp(c.notice,"bad"));
    double at=c.cfg.base+DAY+1, old=corrected(&c.cfg,at);
    c.edit.value[3]=-15;
    keypress(&c,KEY_S,at,43);
    assert(!c.cfg.anchor && c.cfg.rate==-15 && corrected(&c.cfg,at)==old);
    assert(!sample(&c,at,43));
    assert(sample(&c,at+36,44) && c.cfg.rate==-15 && !c.cfg.offset && !c.cfg.anchor);
    assert(sample(&c,at+52,60) && c.page==FACE);
    keypress(&c,KEY_T,at+52,60);
    keypress(&c,KEY_X,at+52,60);
    assert(sample(&c,at+172,180) && c.page==FACE && c.cfg.rate==-15);
    keypress(&c,KEY_T,at+172,180);
    keypress(&c,KEY_X,at+172,180);
    keypress(&c,KEY_X,at+172,180);
    assert(!c.cfg.rate && !c.cfg.anchor);
    keypress(&c,KEY_L,at,181);
    keypress(&c,KEY_SPACE,at,182);
    assert(c.cfg.turn==3 && c.cfg.analog);
    assert(!keypress(&c,KEY_Q,at,183));
    c=(Clock){0};
    double leap=local(2028,3,1,0,0,1);
    keypress(&c,KEY_T,leap,10);
    c.edit=(Edit){.value={23,59,59,0}};
    keypress(&c,KEY_ENTER,leap,11);
    assert(corrected(&c.cfg,leap)==local(2028,2,29,23,59,59));
    setenv("TZ","EST5EDT,M3.2.0,M11.1.0",1);
    tzset();
    double spring=local(2027,3,14,1,59,50);
    keypress(&c,KEY_T,spring,20);
    assert(c.edit.value[0]==3);
    c.edit.value[0]=2;
    keypress(&c,KEY_ENTER,spring,21);
    assert(c.page==EDIT && !strcmp(c.notice,"bad"));
    setenv("TZ","UTC0",1);
    tzset();
    FILE *bad=fopen("settings.txt","w");
    assert(bad);
    fputs("K3V3 nan 0 0 1 7 5",bad);
    fclose(bad);
    assert(!load_settings(&c.cfg));
    puts("7200 deadlines, persistence, 2-point calibration +/-14 s, rejection, timeout, jump, reset OK");
}

static void battery_test(void) {
    level="0"; assert(battery()==0);
    level=" 100 %\n"; assert(battery()==100 && !fallback_reads);
    level="101"; fallback="53%"; assert(battery()==53);
    level=NULL; fallback=" 9\n"; assert(battery()==9);
    command_status=1; assert(battery()==-1);
    command_status=0; level="oops"; fallback="10x"; assert(battery()==-1);
    level="-1"; fallback=NULL; assert(battery()==-1);
    level="78";
    int values[]={100,99,9,1,0,-1,78};
    struct tm d={.tm_year=126,.tm_mon=11,.tm_mday=16,.tm_wday=3,.tm_hour=15,.tm_min=10};
    for (int turn=0;turn<4;turn++) for (int face=0;face<=1;face++) {
        Clock c={.cfg={.turn=turn,.analog=face}};
        for (size_t i=0;i<sizeof values/sizeof *values;i++) {
            c.battery=values[i];
            draw(&c,&d,pixels);
            Rect r;
            assert(pack(memory,320,pixels,turn,&r));
            if (i) {
                assert(r.x2-r.x1<=120 && r.y2-r.y1<=120);
                assert((turn%2?r.x2-r.x1:r.y2-r.y1)<=24);
            }
            int w=turn%2?800:600, black=0;
            for (int y=16;y<28;y++) for (int x=w-58;x<w-28;x++)
                black+=pixels[y*w+x]==0;
            if (c.battery==100) assert(black==360);
            if (!c.battery) assert(!black);
            if (c.battery==1 || c.battery<0) assert(black>0 && black<40);
        }
    }
    puts("Battery: parsing, fallback, invalid readings and gauge-only updates across 8 layouts OK");
}

static void snapshots(void) {
    for (int turn=0;turn<4;turn++) for (int mode=0;mode<5;mode++) {
        Clock c={.cfg={.turn=turn,.analog=mode==1,.rate=20},.battery=78};
        c.page=mode<2?FACE:mode==2?EDIT:mode==3?STATUS:HELP;
        c.edit=(Edit){.value={10,9,0,20},.field=1};
        time_t t=local(2026,12,14,10,8,37);
        c.snapshot=t;
        struct tm tm;
        localtime_r(&t,&tm);
        draw(&c,&tm,pixels);
        memset(memory,0,sizeof memory);
        Rect r;
        assert(pack(memory,320,pixels,turn,&r));
        char name[50];
        snprintf(name,sizeof name,"preview-%d-%d.bin",mode,turn);
        FILE *f=fopen(name,"wb");
        assert(f && fwrite(memory,1,sizeof memory,f)==sizeof memory && !fclose(f));
        assert(!pack(memory,320,pixels,turn,&r));
        if (mode>1) continue;
        for (int j=0;j<60;j++) {
            tm.tm_min=j;
            draw(&c,&tm,pixels);
            memcpy(before,memory,sizeof memory);
            assert(pack(memory,320,pixels,turn,&r));
            assert((r.x1|r.y1|r.x2|r.y2)%4==0 && r.x2<=600 && r.y2<=800);
            for (int y=0;y<800;y++) for (int x=0;x<320;x++) {
                if (memory[y*320+x]!=before[y*320+x])
                    assert(x*2>=r.x1 && x*2<r.x2 && y>=r.y1 && y<r.y2 && x<300);
            }
        }
    }
    puts("20 BB4 snapshots, 480 patch checks incl. stride padding OK");
}

int main(void) {
    timing();
    battery_test();
    event_loop();
    snapshots();
    return 0;
}
