#import <Foundation/Foundation.h>
#import "BBCommon.h"

@interface AudioEngine : NSObject
+ (instancetype)shared;
- (void)startMusicForDifficulty:(BBDifficulty)difficulty;
- (void)stopMusic;
- (void)setMusicVolume:(float)volume;
- (void)setSFXVolume:(float)volume;
// Temporarily mutes the music bus (e.g. while the game is paused) without changing the
// stored music volume; unmuting restores the mixer to the user's volume.
- (void)setMusicMuted:(BOOL)muted;
- (void)playSFX:(BBSFXType)type;
@end
