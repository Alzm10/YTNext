#include "../Tweak/Features/Downloads/LocalLoopRange.h"
#include <assert.h>

int main(void) {
    assert(YTNextLocalLoopCanMarkStart(0, 0.75));
    assert(!YTNextLocalLoopCanMarkStart(0, NAN));
    assert(!YTNextLocalLoopCanMarkStart(-1, 30));
    assert(!YTNextLocalLoopCanMarkStart(29.5, 30));
    const YTNextLocalLoopRange loop = {5, 8};
    assert(YTNextLocalLoopIsValid(loop, 12));
    assert(!YTNextLocalLoopIsValid(loop, 8));
    assert(!YTNextLocalLoopIsValid((YTNextLocalLoopRange){5, 5.25}, 12));
    assert(!YTNextLocalLoopIsValid((YTNextLocalLoopRange){5, INFINITY}, 12));
    assert(YTNextLocalLoopContains(loop, 5));
    assert(YTNextLocalLoopContains(loop, 7.99));
    assert(!YTNextLocalLoopContains(loop, 8));
    assert(!YTNextLocalLoopContains(loop, 4.99));
    assert(!YTNextLocalLoopContains(loop, NAN));
}
