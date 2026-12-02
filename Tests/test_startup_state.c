#include "../Tweak/Runtime/StartupState.h"

#include <assert.h>

int main(void) {
    YTNextStartupState state = {0};
    YTNextStartupStateBegin(&state);
    assert(state.pending && state.interruptedLaunches == 0);
    assert(!YTNextStartupStateIsSafe(state));
    YTNextStartupStateFinish(&state);
    assert(!state.pending);

    for (int count = 0; count < 10; count++) {
        YTNextStartupStateBegin(&state);
        assert(state.interruptedLaunches == 0);
        YTNextStartupStateFinish(&state);
    }

    YTNextStartupStateBegin(&state);
    YTNextStartupStateBegin(&state);
    assert(state.interruptedLaunches == 1 && !YTNextStartupStateIsSafe(state));
    YTNextStartupStateFinish(&state);
    assert(state.interruptedLaunches == 0);

    YTNextStartupStateBegin(&state);
    YTNextStartupStateBegin(&state);
    YTNextStartupStateBegin(&state);
    assert(state.interruptedLaunches == YTNextInterruptedLaunchLimit);
    assert(YTNextStartupStateIsSafe(state));
    YTNextStartupStateBegin(&state);
    assert(state.interruptedLaunches == YTNextInterruptedLaunchLimit);
    YTNextStartupStateFinish(&state);
    assert(YTNextStartupStateIsSafe(state));
    YTNextStartupStateSetManualMode(&state, false);
    assert(!YTNextStartupStateIsSafe(state));
    assert(state.interruptedLaunches == 0);

    YTNextStartupStateSetManualMode(&state, true);
    YTNextStartupStateBegin(&state);
    YTNextStartupStateFinish(&state);
    assert(YTNextStartupStateIsSafe(state));
    YTNextStartupStateSetManualMode(&state, false);
    assert(!YTNextStartupStateIsSafe(state));
    return 0;
}
