#ifndef YTNEXT_LOCAL_LOOP_RANGE_H
#define YTNEXT_LOCAL_LOOP_RANGE_H

#include <math.h>
#include <stdbool.h>

typedef struct {
    double start;
    double end;
} YTNextLocalLoopRange;

static inline bool YTNextLocalLoopCanMarkStart(double start, double duration) {
    return isfinite(start) && isfinite(duration) && start >= 0 && duration - start >= 0.75;
}

static inline bool YTNextLocalLoopIsValid(YTNextLocalLoopRange range, double duration) {
    return YTNextLocalLoopCanMarkStart(range.start, duration) && isfinite(range.end) &&
        range.end - range.start >= 0.5 && duration - range.end >= 0.25;
}

static inline bool YTNextLocalLoopContains(YTNextLocalLoopRange range, double position) {
    return isfinite(position) && position >= range.start && position < range.end;
}

#endif
