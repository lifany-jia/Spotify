#import "LyricAudioMeter.h"
#import <UIKit/UIKit.h>

@interface PlayerProgressControl : UIControl
@property (nonatomic) double value;
@property (nonatomic) double maximumValue;
@property (nonatomic) BOOL waveform;
@property (nonatomic, readonly) UIPanGestureRecognizer *scrubPan;
@property (nonatomic, readonly) BOOL isScrubbing;
- (void)revealWaveformFromCurrentProgress;
- (void)displayWaveform:(LyricWaveform)waveform;
@end

