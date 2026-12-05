#ifndef YTNEXT_LOCAL_AUDIO_DSP_H
#define YTNEXT_LOCAL_AUDIO_DSP_H

#include <stdbool.h>
#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

enum { YTNextAudioBandCount = 3, YTNextAudioMaxChannels = 8 };

typedef struct {
    bool normalize;
    bool speech;
    bool protectPeaks;
    bool smoothStart;
    float bands[YTNextAudioBandCount];
} YTNextAudioDSPSettings;

typedef struct {
    float b0, b1, b2, a1, a2;
    float z1[YTNextAudioMaxChannels], z2[YTNextAudioMaxChannels];
} YTNextAudioBand;

typedef struct {
    YTNextAudioDSPSettings settings;
    unsigned channels;
    unsigned enabledBands;
    YTNextAudioBand filters[YTNextAudioBandCount];
    float meter;
    float meterAttack, meterRelease, gainRate, peakRelease;
    float gain, peakGain;
    unsigned framesToGainUpdate;
    unsigned fadeFrames, fadePosition;
} YTNextAudioDSP;

bool YTNextAudioDSPPrepare(YTNextAudioDSP *dsp, YTNextAudioDSPSettings settings,
    double sampleRate, unsigned channels);
void YTNextAudioDSPReset(YTNextAudioDSP *dsp);
// Each channel pointer addresses its first sample. Stride is in floats.
void YTNextAudioDSPProcess(YTNextAudioDSP *dsp, float *const samples[],
    size_t frames, size_t stride);

#ifdef __cplusplus
}
#endif

#endif
