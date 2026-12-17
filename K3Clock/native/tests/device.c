// Exercise the device entry point with a regular file for mmap, and fake
// evdev and einkfb ioctls. No Kindle device nodes are opened by this test.
#include <assert.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/fb.h>
#include <linux/input.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>
#include "clock.h"

static int depth=4, grabs, updates, keyfd, screenfd;
static bool busy;
static FILE *model;
static unsigned char original[320*HEIGHT], result[320*HEIGHT];
static int open_stub(const char *path,int flags) {
    if (!strcmp(path,"/dev/fb0")) return screenfd=open("test.fb",flags);
    if (!strcmp(path,"/dev/input/event1")) return keyfd=open("test.keys",flags);
    return -1;
}
static FILE *fopen_stub(const char *path,const char *mode) {
    bool gauge=strstr(path,"/luigi_battery0/battery_capacity")!=NULL;
    assert((gauge || !strcmp(path,"/proc/usid")) && !strcmp(mode,"r"));
    model=tmpfile();
    assert(model);
    fputs(gauge?"68%":"B008",model);
    rewind(model);
    return model;
}
static int ioctl_stub(int fd,unsigned long request,void *arg);
#define main device_main
#define ioctl(fd,req,arg) ioctl_stub(fd,req,(void *)(arg))
#define open open_stub
#define fopen fopen_stub
#include "../src/main.c"
#undef fopen
#undef open
#undef ioctl
#undef main
static int ioctl_stub(int fd,unsigned long request,void *arg) {
    if (request==FBIOGET_FSCREENINFO) {
        struct fb_fix_screeninfo *fix=arg;
        strcpy(fix->id,"eink_fb");
        fix->line_length=320;
        fix->smem_len=sizeof original;
    } else if (request==FBIOGET_VSCREENINFO) {
        struct fb_var_screeninfo *var=arg;
        var->bits_per_pixel=depth;
        var->xres=600;
        var->yres=800;
    } else if (request==EVIOCGBIT(EV_KEY,KEY_MAX/8+1)) {
        int codes[]={KEY_R,KEY_T,KEY_BACK,KEY_UP,KEY_DOWN,KEY_RIGHT,KEY_LEFT,194};
        for (unsigned i=0;i<sizeof codes/sizeof *codes;i++)
            ((unsigned char *)arg)[codes[i]/8]|=1u<<(codes[i]%8);
    } else if (request==EVIOCGRAB) {
        assert(fd==keyfd);
        grabs++;
        if (busy) { errno=EBUSY; return -1; }
    } else {
        assert(request==UPDATE_AREA && fd==screenfd && ((Update *)arg)->full);
        updates++;
        if (updates==1) assert(memcmp(fb,original,300));
    }
    return 0;
}
int main(int argc,char **argv) {
    assert(argc==2);
    bool probe=!strcmp(argv[1],"probe");
    busy=!strcmp(argv[1],"busy");
    if (!strcmp(argv[1],"unsupported")) depth=8;
    memset(original,17,sizeof original);
    FILE *f=fopen("test.fb","wb");
    assert(f && fwrite(original,1,sizeof original,f)==sizeof original && fclose(f)==0);
    f=fopen("test.keys","wb");
    struct input_event ev={.type=EV_KEY,.code=KEY_Q,.value=1};
    assert(f && fwrite(&ev,sizeof ev,1,f)==1 && fclose(f)==0);
    assert(save_settings(&(Settings){0}));
    int rc=device_main(2,(char *[]){"k3clock",probe?"--probe":"--run"});
    assert(rc==(busy || depth!=4));
    assert(grabs==(!probe && depth==4));
    assert(updates==(!probe && !busy && depth==4?2:0));
    assert(fcntl(screenfd,F_GETFD)==-1 && errno==EBADF);
    if (depth==4) assert(fcntl(keyfd,F_GETFD)==-1 && errno==EBADF);
    f=fopen("test.fb","rb");
    assert(f && fread(result,1,sizeof result,f)==sizeof result && fclose(f)==0);
    assert(!memcmp(original,result,sizeof original));
    return 0;
}
