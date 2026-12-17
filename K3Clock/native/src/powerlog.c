// Piggyback on existing readings and refreshes. No timer, gauge query or forced sync.
#include "powerlog.h"
#include <errno.h>
#include <fcntl.h>
#include <math.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

enum { WINDOW_SECONDS=3600, BATCH_ROWS=6, FILE_LIMIT=256*1024 };
static const char path[]="battery.log";
static const char header[]=
    "start_local,session_s,elapsed_s,version,policy,face,rotation_deg,"
    "start_pct,end_pct,net_drop_pp,rise_pp,missing,gap,full,partial,partial_px\n";

static void disable(PowerLog *log) {
    log->disabled=true;
    perror("battery.log disabled for this session");
}

// Bound storage to the current file and one backup. The launcher enforces
// single-instance operation. Header and records share the same write.
static void flush(PowerLog *log) {
    if (!log->used || log->disabled) return;
    struct stat st;
    bool fresh=true;
    if (lstat(path,&st)==0) {
        if (!S_ISREG(st.st_mode)) { errno=EINVAL; disable(log); return; }
        if (st.st_size>(off_t)(FILE_LIMIT-log->used)) {
            if (rename(path,"battery.log.1")<0) { disable(log); return; }
        } else fresh=st.st_size==0;
    } else if (errno!=ENOENT) { disable(log); return; }

    int fd=open(path,O_WRONLY|O_CREAT|O_APPEND|O_NOFOLLOW,0600);
    if (fd<0) { disable(log); return; }
    char data[sizeof header + sizeof log->batch];
    size_t len=fresh?sizeof header-1:0;
    if (fresh) memcpy(data,header,len);
    memcpy(data+len,log->batch,log->used);
    len+=log->used;
    for (size_t off=0;off<len;) {
        ssize_t n=write(fd,data+off,len-off);
        if (n<0 && errno==EINTR) continue;
        if (n<=0) {
            if (!n) errno=EIO;
            disable(log);
            break;
        }
        off+=(size_t)n;
    }
    if (close(fd)<0 && !log->disabled) disable(log);
    log->rows=0;
    log->used=0;
}

static void queue_window(PowerLog *log) {
    PowerWindow *w=&log->window;
    time_t start=(time_t)w->start_raw;
    struct tm local;
    char date[32],first[12]="NA",last[12]="NA",drop[12]="NA",angle[12]="mixed";
    if (!localtime_r(&start,&local) ||
        !strftime(date,sizeof date,"%Y-%m-%d %H:%M:%S",&local)) {
        errno=EOVERFLOW;
        disable(log);
        return;
    }
    if (w->first>=0) snprintf(first,sizeof first,"%d",w->first);
    if (w->last>=0) snprintf(last,sizeof last,"%d",w->last);
    if (w->first>=0 && w->last>=0 && w->last_mono>w->start_mono)
        snprintf(drop,sizeof drop,"%d",w->first-w->last);
    if (w->turn>=0) snprintf(angle,sizeof angle,"%d",w->turn*90);
    size_t room=sizeof log->batch-log->used;
    int n=snprintf(log->batch+log->used,room,
        "%s,%.0f,%.0f,%s,%s,%s,%s,%s,%s,%s,%d,%d,%d,%u,%u,%llu\n",
        date,w->start_mono-log->origin,w->last_mono-w->start_mono,K3_VERSION,
        log->system_sleep?"system":"awake",
        w->face<0?"mixed":w->face?"analog":"digital",angle,first,last,drop,
        w->rise,w->missing,w->gap,w->full,w->partial,w->partial_pixels);
    if (n<0 || (size_t)n>=room) { errno=EOVERFLOW; disable(log); return; }
    log->used+=(size_t)n;
    if (++log->rows==BATCH_ROWS) flush(log);
}

static void begin_window(PowerLog *log,double raw,double mono,const Clock *c) {
    // Keep any refreshes already counted before the first sample.
    PowerWindow *w=&log->window;
    w->start_raw=raw;
    w->start_mono=w->last_mono=mono;
    w->first=w->last=w->valid=c->battery;
    w->missing=c->battery<0;
    w->face=c->cfg.analog;
    w->turn=c->cfg.turn;
}

void powerlog_sample(PowerLog *log,double raw,double mono,const Clock *c) {
    if (log->disabled) return;
    if (!log->started) {
        log->started=true;
        log->origin=mono;
        log->deadline=mono+WINDOW_SECONDS;
        begin_window(log,raw,mono,c);
        return;
    }
    PowerWindow *w=&log->window;
    if (w->face!=c->cfg.analog) w->face=-1;
    if (w->turn!=c->cfg.turn) w->turn=-1;
    if (mono-w->last_mono>180 || fabs((raw-w->start_raw)-(mono-w->start_mono))>2)
        w->gap=true;
    w->last_mono=mono;
    w->last=c->battery;
    if (w->last<0) w->missing++;
    else {
        if (w->valid>=0 && w->last>w->valid) w->rise+=w->last-w->valid;
        w->valid=w->last;
    }
    if (mono>=log->deadline) {
        queue_window(log);
        // Reuse the boundary reading. A late callback must not drift all
        // later deadlines, or invent records for hours without observations.
        log->deadline=log->origin+(floor((mono-log->origin)/WINDOW_SECONDS)+1)*WINDOW_SECONDS;
        *w=(PowerWindow){0};
        begin_window(log,raw,mono,c);
    }
}

void powerlog_refresh(PowerLog *log,bool full,Rect rect) {
    if (log->disabled) return;
    if (full) log->window.full++;
    else {
        log->window.partial++;
        log->window.partial_pixels+=(rect.x2-rect.x1)*(rect.y2-rect.y1);
    }
}

void powerlog_finish(PowerLog *log) {
    if (!log->started || log->disabled) return;
    PowerWindow *w=&log->window;
    if (w->last_mono>w->start_mono || w->start_mono==log->origin)
        queue_window(log);
    flush(log);
}
