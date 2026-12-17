#ifndef K3_CLOCK_H
#define K3_CLOCK_H
#include <stdbool.h>
#include <stdint.h>
#include <time.h>

enum { WIDTH=600, HEIGHT=800, PIXELS=WIDTH*HEIGHT, DAY=86400 };
typedef struct {
    double base, offset;
    int rate;  // tenths of a second per day
    int anchor, analog, turn;
} Settings;
typedef struct { int value[4], field; bool reset; } Edit;
typedef enum { FACE, EDIT, HELP, STATUS } Page;
typedef struct {
    Settings cfg;
    Edit edit;
    Page page;
    double last_raw, last_mono, until, snapshot;
    int battery;
    const char *notice;
    bool dirty;
} Clock;
typedef struct { int x1,y1,x2,y2; } Rect;

double corrected(const Settings *s, double raw);
int wait_ms(const Settings *s, double raw);
bool sample(Clock *c, double raw, double mono);
bool keypress(Clock *c, int key, double raw, double mono);
bool load_settings(Settings *s);
bool save_settings(const Settings *s);
void draw(const Clock *c, const struct tm *now, uint8_t *pixels);
bool pack(uint8_t *fb, int stride, const uint8_t *pixels, int turn, Rect *area);
#endif
