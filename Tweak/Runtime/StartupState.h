#ifndef YTNEXT_STARTUP_STATE_H
#define YTNEXT_STARTUP_STATE_H

#include <stdbool.h>

enum { YTNextInterruptedLaunchLimit = 2 };

typedef struct {
    unsigned interruptedLaunches;
    bool pending;
    bool automaticSafeMode;
    bool manualSafeMode;
} YTNextStartupState;

static inline bool YTNextStartupStateIsSafe(YTNextStartupState state) {
    return state.automaticSafeMode || state.manualSafeMode;
}

static inline void YTNextStartupStateBegin(YTNextStartupState *state) {
    if (state->pending && state->interruptedLaunches < YTNextInterruptedLaunchLimit) {
        state->interruptedLaunches++;
    }
    if (state->interruptedLaunches >= YTNextInterruptedLaunchLimit) {
        state->automaticSafeMode = true;
    }
    state->pending = true;
}

static inline void YTNextStartupStateFinish(YTNextStartupState *state) {
    state->pending = false;
    if (!state->automaticSafeMode) state->interruptedLaunches = 0;
}

static inline void YTNextStartupStateSetManualMode(YTNextStartupState *state, bool enabled) {
    state->manualSafeMode = enabled;
    if (!enabled) {
        state->automaticSafeMode = false;
        state->interruptedLaunches = 0;
    }
}

#endif
