#import <Foundation/Foundation.h>
#import "BBCommon.h"

@interface GameSettings : NSObject
@property (nonatomic, assign) BBDifficulty difficulty;
@property (nonatomic, assign) NSInteger characterIndex;
@property (nonatomic, assign) float musicVolume;
@property (nonatomic, assign) float sfxVolume;
+ (instancetype)shared;
- (void)save;
@end
