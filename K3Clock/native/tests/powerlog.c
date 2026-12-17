// Feed the same observations used by the clock without waiting a day.
#include "powerlog.h"
#include <assert.h>
#include <string.h>
#include <unistd.h>

static const double epoch=1767225600; // 2026-01-01 UTC
static void point(PowerLog *log,Clock *c,int second,int battery) {
    c->battery=battery;
    powerlog_sample(log,epoch+second,123.5+second,c);
}

int main(int argc,char **argv) {
    assert(argc==2);
    PowerLog log={0};
    Clock c={0};
    if (!strcmp(argv[1],"day")) {
        for (int m=0;m<=1440;m++) {
            powerlog_refresh(&log,m%60==0,(Rect){440,40,540,240});
            point(&log,&c,m*60,93-m/120);
            if (m==359) assert(access("battery.log",F_OK)!=0);
            if (m==360) assert(access("battery.log",F_OK)==0);
        }
        assert(!log.used && !log.rows);
    } else if (!strcmp(argv[1],"mixed")) {
        log.system_sleep=true;
        point(&log,&c,0,67);
        c.cfg.turn=1;
        c.cfg.analog=1;
        point(&log,&c,60,-1);
        point(&log,&c,120,72);
        point(&log,&c,180,70);
        point(&log,&c,240,68);
    } else if (!strcmp(argv[1],"gap")) {
        point(&log,&c,0,-1);
        point(&log,&c,3600*9,77);
        point(&log,&c,3600*9+60,76);
        c.battery=-1;
        powerlog_sample(&log,epoch+42,123.5+3600*9+120,&c);
    } else if (!strcmp(argv[1],"failure")) {
        for (int h=0;h<=12;h++) point(&log,&c,h*3600,73);
        assert(log.disabled);
    } else {
        assert(!strcmp(argv[1],"short"));
        point(&log,&c,0,0);
    }
    powerlog_finish(&log);
    return 0;
}
