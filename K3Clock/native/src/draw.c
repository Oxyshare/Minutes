#include "clock.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern const uint8_t sprites[];
typedef struct { const char *name; int offset,w,h; } Tile;
static const Tile atlas[]={
#include "art.h"
};
static uint8_t *buf;
static int width,height;
static const char *week[]={"日","一","二","三","四","五","六"};

static int compare(const void *key, const void *item) {
    return strcmp(key,((const Tile *)item)->name);
}

static const Tile *lookup(const char *id) {
    const Tile *t=bsearch(id,atlas,sizeof atlas/sizeof *atlas,sizeof *atlas,compare);
    assert(t);
    return t;
}

static void tile(const char *id, double cx, double cy) {
    const Tile *t=lookup(id);
    int x=floor(cx-t->w*.5+.5), y=floor(cy-t->h*.5+.5);
    assert(x>=0 && y>=0 && x+t->w<=width && y+t->h<=height);
    for (int i=0;i<t->h;i++)
        memcpy(buf+(y+i)*width+x,sprites+t->offset+i*t->w,t->w);
}

static void line(int x,int y,int w,int h) {
    for (int i=0;i<h;i++) memset(buf+(y+i)*width+x,0,w);
}

static void invert(int x,int y,int w,int h) {
    for (int i=y;i<y+h;i++) for (int j=x;j<x+w;j++) buf[i*width+j]^=255;
}

static void digit(int size,int n,int x,int y) {
    char id[24];
    snprintf(id,sizeof id,"%d%d",size,n);
    tile(id,x,y);
}

// Runs of ASCII digits and UTF-8 calendar glyphs with explicit tracking.
static void text(int cx,int cy,const char *str,int size,int cjk,int gap) {
    char ids[24][24];
    int pos[24], n=0, total=0;
    for (const char *p=str; *p;) {
        if (*p==' ') { total+=gap; p++; continue; }
        bool cn=(unsigned char)*p>=128;
        int len=cn?3:1;
        snprintf(ids[n],sizeof ids[n],"%d%.*s",cn?cjk:size,len,p);
        int w=lookup(ids[n])->w;
        pos[n++]=total*2+w;
        total+=w+(cn?5:4);
        p+=len;
    }
    total-=5;
    for (int i=0;i<n;i++) tile(ids[i],cx+(pos[i]-total)*.5,cy);
}

static void date_row(const struct tm *d,int y,bool big,bool weekday) {
    char s[80];
    snprintf(s,sizeof s,"%04d 年  %02d 月  %02d 日%s%s",d->tm_year+1900,
             d->tm_mon+1,d->tm_mday,weekday?"         星期":"",weekday?week[d->tm_wday]:"");
    text(width/2,y,s,big?64:48,big?44:34,big?5:4);
}

static void calendar(const struct tm *d) {
    static const int days[]={31,28,31,30,31,30,31,31,30,31,30,31};
    int y=d->tm_year+1900;
    int count=days[d->tm_mon]+(d->tm_mon==1 && y%4==0 && (y%100!=0 || y%400==0));
    int first=(d->tm_wday-d->tm_mday+35)%7;
    int rows=(first+count+6)/7;
    line(34,356,532,3);
    line(34,432,532,2);
    char id[24];
    for (int i=0;i<7;i++) {
        snprintf(id,sizeof id,"28%s",week[(i+1)%7]);
        tile(id,72+i*76,397);
    }
    for (int day=1;day<=count;day++) {
        int slot=first+day-1;
        snprintf(id,sizeof id,"%c%d",day==d->tm_mday?'t':'d',day);
        tile(id,72+slot%7*76,436+(slot/7+.5)*336/rows);
    }
}

static void digital(const struct tm *d) {
    bool wide=width==800;
    int cx=width/2, cy=wide?245:140, unit=wide?164:122, gap=wide?46:35;
    int numbers[]={d->tm_hour/10,d->tm_hour%10,d->tm_min/10,d->tm_min%10};
    for (int i=0;i<4;i++)
        digit(wide?382:278,numbers[i],cx+(i<2?-gap:gap)+(2*i-3)*unit/2,cy);
    for (int i=-1;i<=1;i+=2) tile(wide?"dot37":"dot28",cx,cy+i*(wide?68:49));
    if (wide) line(46,415,708,3);
    else calendar(d);
    date_row(d,wide?492:300,wide,true);
}

static void hand(int cy,double a,int length,int radius) {
    // Fixed point projection avoids floating-point work in the inner loop on K3.
    int u=lround(4096*sin(a)),v=lround(-4096*cos(a)),pad=radius+2;
    int dx=u*length/4096,dy=v*length/4096;
    for (int y=(dy<0?dy:0)-pad;y<=(dy>0?dy:0)+pad;y++)
        for (int x=(dx<0?dx:0)-pad;x<=(dx>0?dx:0)+pad;x++) {
            int along=u*x+v*y;
            if (along<0 || along>length*4096) continue;
            int ink=radius*4096+2048-abs(v*x-u*y);
            if (ink<=0) continue;
            uint8_t *p=&buf[(cy+y)*width+300+x];
            *p=ink>=4096?0:*p*(4096-ink)/4096;
        }
}

static void analog(const struct tm *d) {
    int cy=width==800?300:316;
    tile("dial",300,cy);
    hand(cy,(d->tm_hour%12+d->tm_min/60.0)*M_PI/6,124,10);
    hand(cy,d->tm_min*M_PI/30,176,5);
    for (int y=-17;y<=17;y++) for (int x=-17;x<=17;x++) {
        int r=x*x+y*y;
        if (r<=289) buf[(cy+y)*width+300+x]=r<=25?255:0;
    }
    char s[40];
    snprintf(s,sizeof s,"星期%s",week[d->tm_wday]);
    if (width==600) {
        date_row(d,665,true,false);
        line(94,742,106,2);
        line(400,742,106,2);
        text(300,743,s,53,39,0);
    } else {
        text(676,467,s,53,34,0);
        line(596,200,160,3);
        line(596,422,160,2);
        snprintf(s,sizeof s,"%04d 年",d->tm_year+1900);
        text(676,156,s,53,34,3);
        snprintf(s,sizeof s,"%02d 月",d->tm_mon+1);
        text(676,251,s,53,34,4);
        snprintf(s,sizeof s,"%02d 日",d->tm_mday);
        text(676,347,s,125,39,5);
    }
}

// Keep the gauge in the top margin, outside the clock digits and dial.
static void gauge(int level) {
    int x=width-62, y=12;
    line(x+2,y,34,2);
    line(x+2,y+18,34,2);
    line(x,y+2,2,16);
    line(x+36,y+2,2,16);
    line(x+39,y+6,3,8);
    if (level<0) {
        line(x+12,y+9,14,2);
        return;
    }
    int fill=(30*level+50)/100;
    if (level>0) line(x+4,y+4,fill?fill:1,12);
    tile("level%",x-18,y+10);
    int right=x-31;
    do {
        char id[]="level0";
        id[5]+=(char)(level%10);
        int w=lookup(id)->w;
        tile(id,right-w*.5,y+10);
        right-=w+2;
        level/=10;
    } while (level);
}

static void hms(const int *v,int row,int selected,bool edit) {
    int spread=width==800?212:180;
    const char *labels[]={"hour","minute","second"};
    for (int i=0;i<3;i++) {
        int x=width/2+(i-1)*spread;
        if (edit) tile(labels[i],x,row-(width==800?77:83));
        digit(125,v[i]/10,x-29,row);
        digit(125,v[i]%10,x+29,row);
        if (i==selected) invert(x-68,row-56,136,112);
        if (i<2) {
            tile("dot28",x+spread/2,row-22);
            tile("dot28",x+spread/2,row+22);
        }
    }
}

static void rate_row(int rate,int y,bool selected) {
    int cx=width/2, n=abs(rate), x=cx+(n>=100?-39:-24);
    tile("drift",cx-184,y);
    tile("unit",cx+205,y);
    tile(rate<0?"64-":"64+",x,y);
    if (n>=100) { x+=30; digit(64,n/100,x,y); }
    digit(64,n/10%10,x+30,y);
    tile("64.",x+52,y+19);
    digit(64,n%10,x+74,y);
    if (selected) invert(cx-79,y-35,188,70);
}

static void panel(const Clock *c) {
    int cx=width/2;
    bool wide=width==800;
    int head=wide?45:61, base=wide?417:536;
    if (c->page==HELP) {
        const char *ids[]={"keys1","keys2","keys3","keys4","keys5","keys6"};
        tile("title3",cx,head);
        line(44,2*head, width-88,3);
        for (int i=0;i<6;i++) tile(ids[i],cx,(wide?145:190)+i*(wide?60:78));
        line(44,height-2*head,width-88,2);
        tile("close",cx,height-head);
    } else if (c->page==STATUS) {
        time_t t=(time_t)c->snapshot;
        struct tm d;
        localtime_r(&t,&d);
        tile("snapshot",cx,head);
        line(34,2*head,width-68,3);
        hms((int[]){d.tm_hour,d.tm_min,d.tm_sec},wide?180:230,-1,false);
        rate_row(c->cfg.rate,wide?290:385,false);
        tile("battery",cx-184,wide?380:490);
        int x=cx+15,y=wide?380:490;
        if (c->battery<0) tile("64-",x,y);
        else {
            if (c->battery==100) digit(64,1,x-30,y);
            if (c->battery>=10) digit(64,c->battery/10%10,x,y);
            digit(64,c->battery%10,x+30,y);
            tile("pct",cx+205,y);
        }
        line(34,base+20,width-68,2);
        if (c->notice) tile(c->notice,cx,wide?490:625);
        tile("close",cx,height-head);
    } else {
        const Edit *e=&c->edit;
        tile("title",cx-171,head);
        tile("local",cx+162,head);
        line(34,wide?81:112,width-68,3);
        hms(e->value,wide?189:233,e->field,true);
        line(34,wide?266:336,width-68,2);
        rate_row(e->value[3],wide?325:421,e->field==3);
        tile("sign",cx,wide?383:493);
        line(34,base,width-68,2);
        tile("adjust",cx,base+(wide?27:44));
        tile(e->reset?"reset":"set",cx,base+(wide?68:98));
        int y=base+(wide?114:166);
        tile("save",cx-179,y);
        tile("clear",cx,y);
        tile("cancel",cx+179,y);
        tile(c->notice?c->notice:"auto",cx,base+(wide?158:226));
    }
}

void draw(const Clock *c, const struct tm *now, uint8_t *pixels) {
    width=c->cfg.turn%2?800:600;
    height=PIXELS/width;
    buf=pixels;
    memset(buf,255,PIXELS);
    if (c->page!=FACE) panel(c);
    else {
        if (c->cfg.analog) analog(now);
        else digital(now);
        gauge(c->battery);
    }
}

// Rotate in software. Even physical x occupies the upper nibble, 15 is black.
bool pack(uint8_t *fb,int stride,const uint8_t *pixels,int turn,Rect *area) {
    const int start[]={0,PIXELS-800,PIXELS-1,799};
    const int step[]={1,-800,-1,800}, row[]={600,1,-600,-1};
    int left=WIDTH,top=HEIGHT,right=0,bottom=0;
    for (int y=0;y<HEIGHT;y++) {
        int i=start[turn]+y*row[turn], inc=step[turn];
        for (int x=0;x<WIDTH;x+=2,i+=2*inc) {
            uint8_t value=255-((pixels[i]&240)|(pixels[i+inc]>>4));
            uint8_t *p=fb+y*stride+x/2;
            if (*p==value) continue;
            *p=value;
            if (x<left) left=x;
            if (y<top) top=y;
            if (x+2>right) right=x+2;
            bottom=y+1;
        }
    }
    if (!bottom) return false;
    *area=(Rect){left&~3,top&~3,(right+3)&~3,(bottom+3)&~3};
    return true;
}
