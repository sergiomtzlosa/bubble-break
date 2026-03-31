#import <Foundation/Foundation.h>
#import "LevelConfig.h"

@interface LevelsManager : NSObject
+ (NSInteger)totalLevels;
+ (LevelConfig *)configForLevel:(NSInteger)level difficulty:(BBDifficulty)difficulty;
@end
