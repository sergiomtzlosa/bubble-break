#import <Foundation/Foundation.h>
#import "BBCommon.h"

@interface LevelConfig : NSObject
@property (nonatomic, assign) NSInteger level;
@property (nonatomic, assign) BBDifficulty difficulty;
@property (nonatomic, assign) NSInteger initialBubbles;
@property (nonatomic, assign) NSTimeInterval timeLimit;
@property (nonatomic, assign) CGFloat speedScale;
@property (nonatomic, assign) CGFloat sizeScale;
@property (nonatomic, assign) CGFloat baseHue;
@property (nonatomic, copy) NSArray<NSNumber *> *shapeTypes;
@property (nonatomic, assign) uint32_t seed;
@end
