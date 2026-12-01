#import <AVFoundation/AVFoundation.h>

float LyricSampleLevel(const float *samples, UInt32 count);

enum { LyricWaveformCount = 64 };
typedef struct { float bars[LyricWaveformCount]; } LyricWaveform;
LyricWaveform LyricMeasureWaveform(const float *samples, UInt32 frames, UInt32 channels);

@interface LyricAudioMeter : NSObject
@property (nonatomic, readonly) float level;
@property (nonatomic, readonly) LyricWaveform waveform;
- (void)observeItem:(AVPlayerItem *)item;
@end
