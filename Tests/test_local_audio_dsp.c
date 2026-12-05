#include "../Tweak/Features/Downloads/LocalAudioDSP.h"

#include <assert.h>
#include <math.h>

enum { frames = 4096 };
static const double tau = 6.283185307179586;

static void fillTone(float *audio, double rate, double frequency, float amplitude) {
    for (unsigned frame = 0; frame < frames; frame++) {
        audio[frame] = amplitude * (float)sin(tau * frequency * frame / rate);
    }
}

static float tailRMS(const float *audio) {
    double sum = 0;
    for (unsigned frame = frames / 2; frame < frames; frame++) {
        sum += audio[frame] * audio[frame];
    }
    return (float)sqrt(sum / (frames / 2));
}

static void checkEQ(double rate) {
    float bass[frames], presence[frames];
    float *channels[] = {bass, presence};
    YTNextAudioDSP dsp;
    assert(YTNextAudioDSPPrepare(&dsp, (YTNextAudioDSPSettings){.bands = {6, 0, 0}}, rate, 2));
    fillTone(bass, rate, 120, 0.1f);
    fillTone(presence, rate, 1600, 0.1f);
    YTNextAudioDSPProcess(&dsp, channels, frames, 1);
    assert(tailRMS(bass) > 0.125f && tailRMS(bass) < 0.150f);
    assert(tailRMS(presence) > 0.069f && tailRMS(presence) < 0.074f);

    assert(YTNextAudioDSPPrepare(&dsp, (YTNextAudioDSPSettings){.speech = true}, rate, 2));
    fillTone(bass, rate, 120, 0.1f);
    fillTone(presence, rate, 1600, 0.1f);
    YTNextAudioDSPProcess(&dsp, channels, frames, 1);
    assert(tailRMS(bass) < 0.052f);
    assert(tailRMS(presence) > 0.108f);
}

static void checkLeveling(float input, bool shouldBoost) {
    YTNextAudioDSP dsp;
    assert(YTNextAudioDSPPrepare(&dsp, (YTNextAudioDSPSettings){.normalize = true}, 48000, 1));
    float audio[frames];
    float *channels[] = {audio};
    for (unsigned block = 0; block < 60; block++) {
        fillTone(audio, 48000, 1000, input);
        YTNextAudioDSPProcess(&dsp, channels, frames, 1);
    }
    const float originalRMS = input / sqrtf(2.0f);
    const float actualRMS = tailRMS(audio);
    assert(shouldBoost ? actualRMS > originalRMS * 1.5f : actualRMS < originalRMS * 0.6f);
    assert(actualRMS <= originalRMS * 2.01f);
}

static void checkInterleaved(void) {
    YTNextAudioDSP dsp;
    float audio[] = {1.8f, 0.9f, -3, -1.5f, 0.5f, 0.25f, NAN, INFINITY};
    float *channels[] = {audio, audio + 1};
    assert(YTNextAudioDSPPrepare(&dsp, (YTNextAudioDSPSettings){.protectPeaks = true}, 44100, 2));
    YTNextAudioDSPProcess(&dsp, channels, 4, 2);
    for (unsigned i = 0; i < 8; i += 2) {
        assert(isfinite(audio[i]) && isfinite(audio[i + 1]));
        assert(fabsf(audio[i]) <= 0.891251f && fabsf(audio[i + 1]) <= 0.891251f);
        assert(fabsf(audio[i] - 2.0f * audio[i + 1]) < 1e-6f);
    }
    assert(audio[6] == 0 && audio[7] == 0);
}

static void checkReset(void) {
    YTNextAudioDSP dsp;
    assert(YTNextAudioDSPPrepare(&dsp, (YTNextAudioDSPSettings){.smoothStart = true}, 48000, 1));
    float audio[frames];
    float *channels[] = {audio};
    for (unsigned frame = 0; frame < frames; frame++) audio[frame] = 0.25f;
    YTNextAudioDSPProcess(&dsp, channels, frames, 1);
    assert(audio[0] == 0 && audio[575] < 0.25f && audio[576] == 0.25f);
    YTNextAudioDSPReset(&dsp);
    audio[0] = 0.25f;
    YTNextAudioDSPProcess(&dsp, channels, 1, 1);
    assert(audio[0] == 0);
}

static void checkEightChannels(void) {
    YTNextAudioDSP dsp;
    assert(YTNextAudioDSPPrepare(&dsp, (YTNextAudioDSPSettings){.protectPeaks = true}, 192000, 8));
    float audio[] = {2, 1, 0, -1, -2, -0.5f, 0.5f, -0.25f};
    float *channels[] = {audio, audio + 1, audio + 2, audio + 3, audio + 4, audio + 5, audio + 6, audio + 7};
    YTNextAudioDSPProcess(&dsp, channels, 1, 8);
    assert(audio[0] <= 0.891251f && audio[1] == audio[0] / 2.0f);
    assert(audio[2] == 0 && audio[4] == -audio[0]);
}

int main(void) {
    YTNextAudioDSP dsp;
    YTNextAudioDSPSettings defaults = {0};
    assert(!YTNextAudioDSPPrepare(&dsp, defaults, NAN, 2));
    assert(!YTNextAudioDSPPrepare(&dsp, defaults, 4000, 2));
    assert(!YTNextAudioDSPPrepare(&dsp, defaults, 384000, 2));
    assert(!YTNextAudioDSPPrepare(&dsp, defaults, 44100, 0));
    assert(!YTNextAudioDSPPrepare(&dsp, defaults, 44100, 9));
    assert(sizeof(dsp) < 512);
    checkEQ(44100);
    checkEQ(48000);
    checkEQ(96000);
    checkLeveling(0.035f, true);
    checkLeveling(0.7f, false);
    checkInterleaved();
    checkEightChannels();
    checkReset();
}
