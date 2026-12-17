#ifndef K3_POWERLOG_H
#define K3_POWERLOG_H
#include "clock.h"
#include <stddef.h>

#define K3_VERSION "3.0.2"

typedef struct {
    double start_raw, start_mono, last_mono;
    int first, last, valid, rise, missing;
    int face, turn;
    bool gap;
    unsigned full, partial;
    unsigned long long partial_pixels;
} PowerWindow;

typedef struct {
    PowerWindow window;
    double origin, deadline;
    unsigned rows;
    bool started, disabled, system_sleep;
    size_t used;
    char batch[2048];
} PowerLog;

void powerlog_sample(PowerLog *log, double raw, double mono, const Clock *clock);
void powerlog_refresh(PowerLog *log, bool full, Rect rect);
void powerlog_finish(PowerLog *log);
#endif
