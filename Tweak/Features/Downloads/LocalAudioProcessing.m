#import "LocalAudioProcessing.h"

#import <CoreFoundation/CoreFoundation.h>
#import <MediaToolbox/MediaToolbox.h>
#include <math.h>
#include <stdint.h>
#include <stdlib.h>

NSString *const YTNextLocalAudioSettingsKey = @"YTKACE.Preference.Player.LocalAudio";
NSNotificationName const YTNextLocalAudioSettingsChanged = @"YTNextLocalAudioSettingsChanged";

static BOOL AudioBool(id value, BOOL fallback) {
    return [value isKindOfClass:NSNumber.class] &&
        CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID() ? [value boolValue] : fallback;
}

NSDictionary<NSString *, id> *YTNextLocalAudioSettings(id stored) {
    NSDictionary *settings = [stored isKindOfClass:NSDictionary.class] ? stored : @{};
    NSMutableArray *bands = [NSMutableArray arrayWithCapacity:YTNextAudioBandCount];
    NSArray *input = [settings[@"bands"] isKindOfClass:NSArray.class] ? settings[@"bands"] : @[];
    for (NSUInteger index = 0; index < YTNextAudioBandCount; index++) {
        id number = index < input.count ? input[index] : nil;
        double value = [number isKindOfClass:NSNumber.class] ? [number doubleValue] : 0;
        [bands addObject:@(isfinite(value) ? round(fmin(9.0, fmax(-9.0, value))) : 0)];
    }
    return @{
        @"enabled": @(AudioBool(settings[@"enabled"], NO)),
        @"normalize": @(AudioBool(settings[@"normalize"], NO)),
        @"speech": @(AudioBool(settings[@"speech"], NO)),
        @"protectPeaks": @(AudioBool(settings[@"protectPeaks"], YES)),
        @"smoothStart": @(AudioBool(settings[@"smoothStart"], NO)),
        @"bands": [bands copy],
    };
}

void YTNextSaveLocalAudioSettings(NSDictionary<NSString *, id> *settings) {
    [NSUserDefaults.standardUserDefaults setObject:YTNextLocalAudioSettings(settings)
                                          forKey:YTNextLocalAudioSettingsKey];
    [NSNotificationCenter.defaultCenter postNotificationName:YTNextLocalAudioSettingsChanged object:nil];
}

BOOL YTNextLocalAudioProcessingEnabled(NSDictionary<NSString *, id> *settings) {
    if (![settings[@"enabled"] boolValue]) return NO;
    if ([settings[@"normalize"] boolValue] || [settings[@"speech"] boolValue] ||
        [settings[@"protectPeaks"] boolValue] || [settings[@"smoothStart"] boolValue]) return YES;
    for (NSNumber *band in settings[@"bands"]) {
        if (band.floatValue != 0) return YES;
    }
    return NO;
}

typedef struct {
    YTNextAudioDSPSettings settings;
    YTNextAudioDSP dsp;
    Boolean supported;
    Boolean planar;
} YTNextLocalAudioTap;

static void AudioInit(MTAudioProcessingTapRef tap, void *clientInfo, void **storage) {
    (void)tap;
    *storage = clientInfo;
}

static void AudioFinalize(MTAudioProcessingTapRef tap) {
    free(MTAudioProcessingTapGetStorage(tap));
}

static void AudioPrepare(MTAudioProcessingTapRef tap, CMItemCount maximumFrames,
                         const AudioStreamBasicDescription *format) {
    (void)maximumFrames;
    YTNextLocalAudioTap *state = MTAudioProcessingTapGetStorage(tap);
    state->planar = (format->mFormatFlags & kAudioFormatFlagIsNonInterleaved) != 0;
    const UInt32 required = kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked;
    const UInt32 endian = kAudioFormatFlagIsBigEndian;
    state->supported = format->mFormatID == kAudioFormatLinearPCM &&
        (format->mFormatFlags & required) == required &&
        (format->mFormatFlags & endian) == (kAudioFormatFlagsNativeEndian & endian) &&
        format->mBitsPerChannel == 32 &&
        format->mBytesPerFrame == sizeof(float) * (state->planar ? 1 : format->mChannelsPerFrame) &&
        YTNextAudioDSPPrepare(&state->dsp, state->settings, format->mSampleRate, format->mChannelsPerFrame);
}

static void AudioProcess(MTAudioProcessingTapRef tap, CMItemCount requestedFrames,
                         MTAudioProcessingTapFlags flags, AudioBufferList *buffers,
                         CMItemCount *actualFrames, MTAudioProcessingTapFlags *resultFlags) {
    *actualFrames = 0;
    *resultFlags = 0;
    OSStatus status = MTAudioProcessingTapGetSourceAudio(tap, requestedFrames, buffers,
        resultFlags, NULL, actualFrames);
    YTNextLocalAudioTap *state = MTAudioProcessingTapGetStorage(tap);
    if (status != noErr || *actualFrames <= 0 || !state->supported) return;

    const unsigned channels = state->dsp.channels;
    const unsigned requiredBuffers = state->planar ? channels : 1;
    const unsigned stride = state->planar ? 1 : channels;
    const size_t frames = (size_t)*actualFrames;
    if (buffers->mNumberBuffers != requiredBuffers || frames > UINT32_MAX / sizeof(float) / stride) return;
    for (unsigned index = 0; index < requiredBuffers; index++) {
        AudioBuffer buffer = buffers->mBuffers[index];
        if (buffer.mData == NULL || buffer.mNumberChannels != stride ||
            buffer.mDataByteSize < frames * stride * sizeof(float)) return;
    }
    float *samples[YTNextAudioMaxChannels];
    for (unsigned channel = 0; channel < channels; channel++) {
        samples[channel] = state->planar ? buffers->mBuffers[channel].mData :
            (float *)buffers->mBuffers[0].mData + channel;
    }
    if ((flags | *resultFlags) & kMTAudioProcessingTapFlag_StartOfStream) {
        YTNextAudioDSPReset(&state->dsp);
    }
    YTNextAudioDSPProcess(&state->dsp, samples, frames, stride);
}

AVAudioMix *YTNextLocalAudioMix(AVAssetTrack *track, NSDictionary<NSString *, id> *settings) {
    if (!YTNextLocalAudioProcessingEnabled(settings)) return nil;
    YTNextLocalAudioTap *state = calloc(1, sizeof(*state));
    if (state == NULL) return nil;
    state->settings = (YTNextAudioDSPSettings){
        .normalize = [settings[@"normalize"] boolValue],
        .speech = [settings[@"speech"] boolValue],
        .protectPeaks = [settings[@"protectPeaks"] boolValue],
        .smoothStart = [settings[@"smoothStart"] boolValue],
    };
    NSArray *bands = settings[@"bands"];
    for (NSUInteger band = 0; band < YTNextAudioBandCount; band++) {
        state->settings.bands[band] = [bands[band] floatValue];
    }
    MTAudioProcessingTapCallbacks callbacks = {
        .version = kMTAudioProcessingTapCallbacksVersion_0,
        .clientInfo = state,
        .init = AudioInit,
        .finalize = AudioFinalize,
        .prepare = AudioPrepare,
        .process = AudioProcess,
    };
    MTAudioProcessingTapRef tap = NULL;
    if (MTAudioProcessingTapCreate(kCFAllocatorDefault, &callbacks,
        kMTAudioProcessingTapCreationFlag_PostEffects, &tap) != noErr) {
        free(state);
        return nil;
    }
    AVMutableAudioMixInputParameters *input = [AVMutableAudioMixInputParameters audioMixInputParametersWithTrack:track];
    input.audioTapProcessor = tap;
    CFRelease(tap);
    AVMutableAudioMix *mix = [AVMutableAudioMix audioMix];
    mix.inputParameters = @[input];
    return mix;
}
