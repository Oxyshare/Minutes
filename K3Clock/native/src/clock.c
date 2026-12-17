#include "clock.h"
#include <linux/input.h>
#include <math.h>
#include <stdio.h>
#include <unistd.h>

static bool valid(const Settings *s) {
    return s->base >= 0 && s->base < 1e11 && fabs(s->offset) <= DAY &&
        s->rate >= -600 && s->rate <= 600 && s->turn >= 0 && s->turn < 4 &&
        (s->analog==0 || s->analog==1) && (s->anchor==0 || s->anchor==1) &&
        (s->base>0 || (!s->anchor && !s->rate && !s->offset));
}

bool load_settings(Settings *s) {
    FILE *f=fopen("settings.txt","r");
    if (!f) return access("settings.txt",F_OK)!=0;
    Settings tmp={0};
    char more;
    int n=fscanf(f,"K3V3 %lf %lf %d %d %d %d %c",&tmp.base,&tmp.offset,
                 &tmp.rate,&tmp.anchor,&tmp.analog,&tmp.turn,&more);
    fclose(f);
    if (n!=6 || !valid(&tmp)) return false;
    *s=tmp;
    return true;
}

bool save_settings(const Settings *s) {
    if (!valid(s)) return false;
    FILE *f=fopen("settings.tmp","w");
    if (!f) return false;
    bool ok=fprintf(f,"K3V3 %.9f %.9f %d %d %d %d\n",s->base,s->offset,s->rate,
                    s->anchor,s->analog,s->turn)>0 && fflush(f)==0 && fsync(fileno(f))==0;
    if (fclose(f)!=0) ok=false;
    return ok && rename("settings.tmp","settings.txt")==0;
}

double corrected(const Settings *s, double raw) {
    return raw+s->offset+(raw-s->base)*s->rate/(10.0*DAY);
}

int wait_ms(const Settings *s, double raw) {
    double now=corrected(s,raw);
    double left=(floor(now/60)+1)*60-now;
    return (int)ceil(1000*left/(1+s->rate/(10.0*DAY)));
}

static void status(Clock *c, const char *notice, double raw, double mono) {
    c->page=STATUS;
    c->notice=notice;
    c->snapshot=corrected(&c->cfg,raw);
    c->until=mono+15;
}

// A wall clock step invalidates the previous offset and two-point reference.
bool sample(Clock *c, double raw, double mono) {
    Settings *s=&c->cfg;
    bool jump=(c->last_raw && fabs((raw-c->last_raw)-(mono-c->last_mono))>2)
        || raw<s->base-2 || fabs(corrected(s,raw)-raw)>DAY;
    c->last_raw=raw;
    c->last_mono=mono;
    if (jump && (s->anchor || s->offset || s->rate || c->page==EDIT)) {
        s->base=raw;
        s->offset=0;
        s->anchor=0;
        c->dirty=true;
        status(c,"jump",raw,mono);
        return true;
    }
    if (c->page!=FACE && mono>=c->until) {
        c->page=FACE;
        return true;
    }
    return false;
}

static bool sync_local(Clock *c, double raw, bool estimate) {
    Edit *e=&c->edit;
    Settings *s=&c->cfg;
    double elapsed=raw-s->base;
    if (estimate && (!s->anchor || elapsed<DAY)) {
        c->notice="short";
        return false;
    }
    time_t t=(time_t)raw;
    struct tm today;
    localtime_r(&t,&today);
    double best=DAY;
    // Round-trip candidates to reject nonexistent local times and select
    // the nearer occurrence of a repeated hour at a DST boundary.
    for (int d=-1; d<=1; d++) for (int dst=-1; dst<=1; dst++) {
        struct tm candidate=today;
        candidate.tm_mday+=d;
        candidate.tm_hour=e->value[0];
        candidate.tm_min=e->value[1];
        candidate.tm_sec=e->value[2];
        candidate.tm_isdst=dst;
        time_t match=mktime(&candidate);
        struct tm check;
        if (match<0 || !localtime_r(&match,&check)) continue;
        if (check.tm_hour==e->value[0] && check.tm_min==e->value[1] &&
            check.tm_sec==e->value[2] && fabs(match-raw)<fabs(best)) best=match-raw;
    }
    if (fabs(best)>12*3600) { c->notice="bad"; return false; }
    double rate=estimate ? round((best-s->offset)*10*DAY/elapsed) : e->value[3];
    if (fabs(rate)>600) { c->notice="bad"; return false; }
    s->base=raw;
    s->offset=best;
    s->rate=(int)rate;
    s->anchor=1;
    return true;
}

static void edit_key(Clock *c, int k, double raw, double mono) {
    Edit *e=&c->edit;
    Settings *s=&c->cfg;
    c->until=mono+120;
    c->notice=NULL;
    if (e->reset && k!=KEY_X) { e->reset=false; return; }
    if (k==KEY_X && !e->reset) { e->reset=true; return; }
    if (k==KEY_X || k==KEY_S || k==KEY_ENTER || k==194 || k==KEY_A) {
        if (k==KEY_X || k==KEY_S) {
            s->offset=k==KEY_S ? corrected(s,raw)-raw : 0;
            s->rate=k==KEY_S ? e->value[3] : 0;
            s->base=raw;
            s->anchor=0;
        } else if (!sync_local(c,raw,k==KEY_A)) return;
        c->dirty=true;
        c->page=FACE;
        if (k==KEY_A) status(c,"saved",raw,mono);
        return;
    }
    if (k==KEY_LEFT || k==KEY_RIGHT) e->field=(e->field+(k==KEY_RIGHT?1:3))%4;
    bool fast=k==104 || k==191 || k==109 || k==193;
    if (!fast && k!=KEY_UP && k!=KEY_DOWN) return;
    int step=fast ? (e->field==3?10:5) : 1;
    if (k==KEY_DOWN || k==109 || k==193) step=-step;
    int v=e->value[e->field]+step, mod=e->field==0?24:60;
    e->value[e->field]=e->field==3 ? (v>600?600:v< -600?-600:v) : (v+mod)%mod;
}

bool keypress(Clock *c, int k, double raw, double mono) {
    if (c->page==HELP || c->page==STATUS) { c->page=FACE; return true; }
    if (k==KEY_BACK || k==KEY_Q || k==KEY_HOME) {
        if (c->page==FACE) return false;
        c->page=FACE;
    } else if (c->page==EDIT) edit_key(c,k,raw,mono);
    else if (k==KEY_T) {
        time_t next=(time_t)(floor(corrected(&c->cfg,raw)/60)+1)*60;
        struct tm d;
        localtime_r(&next,&d);
        c->edit=(Edit){.value={d.tm_hour,d.tm_min,0,c->cfg.rate}};
        c->page=EDIT;
        c->notice=NULL;
        c->until=mono+120;
    } else if (k==KEY_B) status(c,NULL,raw,mono);
    else if (k==KEY_H || k==KEY_MENU) { c->page=HELP; c->until=mono+60; }
    else if (k==KEY_R || k==KEY_L) {
        c->cfg.turn=(c->cfg.turn+(k==KEY_R?1:3))%4;
        c->dirty=true;
    } else if (k==KEY_SPACE || k==KEY_ENTER || k==194) {
        c->cfg.analog^=1;
        c->dirty=true;
    }
    return true;
}
