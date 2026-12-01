#import "LyricAudioMeter.h"
#import <MediaToolbox/MediaToolbox.h>
#import <stdatomic.h>

float LyricSampleLevel(const float *samples, UInt32 count) {
    if (!count) return 0;
    double sum = 0;
    for (UInt32 i = 0; i < count; i++) sum += samples[i] * samples[i];
    return fmin(1, sqrt(sum / count) * 2.5);
}

LyricWaveform LyricMeasureWaveform(const float *samples, UInt32 frames, UInt32 channels) {
    LyricWaveform result = {0};
    if (!samples || !frames || !channels) return result;
    for (NSUInteger i = 0; i < LyricWaveformCount; i++) {
        NSUInteger start = i * frames / LyricWaveformCount;
        NSUInteger end = MAX(start + 1, (i + 1) * frames / LyricWaveformCount);
        double energy = 0;
        for (NSUInteger j = start * channels; j < end * channels; j++)
            energy += samples[j] * samples[j];
        float rms = sqrt(energy / ((end - start) * channels));
        result.bars[i] = tanhf(2.4f * rms);
    }
    return result;
}

@implementation LyricAudioMeter {
    _Atomic(float) _level;
    _Atomic(float) _bars[LyricWaveformCount];
    BOOL _floatPCM;
}

static void initializeTap(MTAudioProcessingTapRef tap, void *info, void **storage) {
    *storage = (void *)CFRetain(info);
}
static void finalizeTap(MTAudioProcessingTapRef tap) {
    CFRelease(MTAudioProcessingTapGetStorage(tap));
}
static void prepareTap(MTAudioProcessingTapRef tap, CMItemCount frames, const AudioStreamBasicDescription *format) {
    LyricAudioMeter *meter = (__bridge LyricAudioMeter *)MTAudioProcessingTapGetStorage(tap);
    meter->_floatPCM = format->mFormatID == kAudioFormatLinearPCM &&
        (format->mFormatFlags & kAudioFormatFlagIsFloat) && format->mBitsPerChannel == 32;
}
static void processTap(MTAudioProcessingTapRef tap, CMItemCount requested, MTAudioProcessingTapFlags flags,
                       AudioBufferList *buffers, CMItemCount *frames, MTAudioProcessingTapFlags *outputFlags) {
    OSStatus status = MTAudioProcessingTapGetSourceAudio(tap, requested, buffers, outputFlags, NULL, frames);
    LyricAudioMeter *meter = (__bridge LyricAudioMeter *)MTAudioProcessingTapGetStorage(tap);
    float level = 0;
    LyricWaveform waveform = {0};
    if (status == noErr && meter->_floatPCM && *frames > 0) {
        for (UInt32 i = 0; i < buffers->mNumberBuffers; i++) {
            AudioBuffer buffer = buffers->mBuffers[i];
            UInt32 count = (UInt32)MIN(buffer.mDataByteSize / sizeof(float), *frames * buffer.mNumberChannels);
            if (!buffer.mData || !buffer.mNumberChannels) continue;
            level = fmaxf(level, LyricSampleLevel(buffer.mData, count));
            LyricWaveform channel = LyricMeasureWaveform(buffer.mData, count / buffer.mNumberChannels, buffer.mNumberChannels);
            for (NSUInteger j = 0; j < LyricWaveformCount; j++)
                waveform.bars[j] = fmaxf(waveform.bars[j], channel.bars[j]);
        }
    }
    for (NSUInteger i = 0; i < LyricWaveformCount; i++)
        atomic_store_explicit(&meter->_bars[i], waveform.bars[i], memory_order_relaxed);
    atomic_store_explicit(&meter->_level, level, memory_order_relaxed);
}
- (LyricWaveform)waveform {
    LyricWaveform waveform;
    for (NSUInteger i = 0; i < LyricWaveformCount; i++)
        waveform.bars[i] = atomic_load_explicit(&_bars[i], memory_order_relaxed);
    return waveform;
}
- (float)level { return atomic_load_explicit(&_level, memory_order_relaxed); }

- (void)observeItem:(AVPlayerItem *)item {
    __weak AVPlayerItem *target = item;
    [item.asset loadTracksWithMediaType:AVMediaTypeAudio completionHandler:^(NSArray<AVAssetTrack *> *tracks, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            AVPlayerItem *current = target;
            if (!current || !tracks.firstObject) return;
            MTAudioProcessingTapCallbacks callbacks = {0, (__bridge void *)self, initializeTap, finalizeTap, prepareTap, NULL, processTap};
            MTAudioProcessingTapRef tap = NULL;
            if (MTAudioProcessingTapCreate(NULL, &callbacks, kMTAudioProcessingTapCreationFlag_PostEffects, &tap) != noErr) return;
            AVMutableAudioMixInputParameters *input = [AVMutableAudioMixInputParameters audioMixInputParametersWithTrack:tracks.firstObject];
            input.audioTapProcessor = tap;
            CFRelease(tap);
            AVMutableAudioMix *mix = [AVMutableAudioMix audioMix];
            mix.inputParameters = @[input];
            current.audioMix = mix;
        });
    }];
}
@end
