#include "LocalAudioDSP.h"

#include <math.h>
#include <string.h>

static float clamp(float value, float lower, float upper) {
    return fmaxf(lower, fminf(upper, value));
}

static float smoothing(double rate, double seconds) {
    return (float)-expm1(-1.0 / (rate * seconds));
}

static YTNextAudioBand peakFilter(double rate, double frequency, double gain) {
    const double amplitude = pow(10.0, gain / 40.0);
    const double omega = 6.283185307179586 * frequency / rate;
    const double alpha = sin(omega) / (2.0 * 0.7);
    const double common = -2.0 * cos(omega);
    const double a0 = 1.0 + alpha / amplitude;
    return (YTNextAudioBand){
        .b0 = (float)((1.0 + alpha * amplitude) / a0),
        .b1 = (float)(common / a0),
        .b2 = (float)((1.0 - alpha * amplitude) / a0),
        .a1 = (float)(common / a0),
        .a2 = (float)((1.0 - alpha / amplitude) / a0),
    };
}

void YTNextAudioDSPReset(YTNextAudioDSP *dsp) {
    for (unsigned band = 0; band < YTNextAudioBandCount; band++) {
        memset(dsp->filters[band].z1, 0, sizeof(dsp->filters[band].z1));
        memset(dsp->filters[band].z2, 0, sizeof(dsp->filters[band].z2));
    }
    dsp->meter = 0.0144f;
    dsp->gain = 1.0f;
    dsp->peakGain = 1.0f;
    dsp->framesToGainUpdate = 0;
    dsp->fadePosition = 0;
}

bool YTNextAudioDSPPrepare(YTNextAudioDSP *dsp, YTNextAudioDSPSettings settings,
    double sampleRate, unsigned channels) {
    if (!isfinite(sampleRate) || sampleRate < 8000 || sampleRate > 192000 ||
        channels == 0 || channels > YTNextAudioMaxChannels) return false;
    *dsp = (YTNextAudioDSP){.settings = settings, .channels = channels};
    const double frequencies[YTNextAudioBandCount] = {120.0, 1600.0, 3200.0};
    const float speech[YTNextAudioBandCount] = {-4.0f, 4.0f, 2.0f};
    for (unsigned band = 0; band < YTNextAudioBandCount; band++) {
        float gain = isfinite(settings.bands[band]) ? settings.bands[band] : 0;
        gain = clamp(gain, -9.0f, 9.0f);
        if (settings.speech) gain += speech[band];
        if (gain == 0) continue;
        dsp->filters[dsp->enabledBands++] = peakFilter(sampleRate, frequencies[band], gain);
    }
    dsp->meterAttack = smoothing(sampleRate, 0.12);
    dsp->meterRelease = smoothing(sampleRate, 0.85);
    dsp->gainRate = smoothing(sampleRate, 0.25) * 32.0f;
    dsp->peakRelease = smoothing(sampleRate, 0.06);
    dsp->fadeFrames = settings.smoothStart ? (unsigned)(sampleRate * 0.012) : 0;
    YTNextAudioDSPReset(dsp);
    return true;
}

static float applyBand(YTNextAudioBand *filter, unsigned channel, float input) {
    float output = filter->b0 * input + filter->z1[channel];
    float z1 = filter->b1 * input - filter->a1 * output + filter->z2[channel];
    float z2 = filter->b2 * input - filter->a2 * output;
    filter->z1[channel] = fabsf(z1) < 1e-20f ? 0.0f : z1;
    filter->z2[channel] = fabsf(z2) < 1e-20f ? 0.0f : z2;
    return output;
}

void YTNextAudioDSPProcess(YTNextAudioDSP *dsp, float *const samples[],
    size_t frames, size_t stride) {
    for (size_t frame = 0; frame < frames; frame++) {
        float levels[YTNextAudioMaxChannels];
        float power = 0.0f;
        float peak = 0.0f;
        for (unsigned channel = 0; channel < dsp->channels; channel++) {
            float input = samples[channel][frame * stride];
            input = isfinite(input) ? clamp(input, -8.0f, 8.0f) : 0.0f;
            float output = input;
            for (unsigned band = 0; band < dsp->enabledBands; band++) {
                output = applyBand(&dsp->filters[band], channel, output);
            }
            levels[channel] = output;
            power += output * output;
            peak = fmaxf(peak, fabsf(output));
        }
        if (dsp->settings.normalize) {
            power /= (float)dsp->channels;
            float meterRate = power > dsp->meter ? dsp->meterAttack : dsp->meterRelease;
            dsp->meter += (power - dsp->meter) * meterRate;
            if (dsp->framesToGainUpdate == 0) {
                // Gate near-silence to avoid boosting noise between phrases.
                float target = dsp->meter > 0.00001f
                    ? clamp(0.12f / sqrtf(dsp->meter), 0.35f, 2.0f) : 1.0f;
                dsp->gain += (target - dsp->gain) * dsp->gainRate;
                dsp->framesToGainUpdate = 32;
            }
            dsp->framesToGainUpdate--;
        }
        float gain = dsp->gain;
        if (dsp->settings.protectPeaks) {
            const float ceiling = 0.89125094f; // -1 dBFS sample peak
            float scaledPeak = peak * gain;
            float target = scaledPeak > ceiling ? ceiling / scaledPeak : 1.0f;
            dsp->peakGain = fminf(target, dsp->peakGain + (1.0f - dsp->peakGain) * dsp->peakRelease);
            gain *= dsp->peakGain;
        }
        if (dsp->fadePosition < dsp->fadeFrames) {
            gain *= (float)dsp->fadePosition++ / (float)dsp->fadeFrames;
        }
        for (unsigned channel = 0; channel < dsp->channels; channel++) {
            samples[channel][frame * stride] = levels[channel] * gain;
        }
    }
}
