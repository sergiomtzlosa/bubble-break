#import "LevelsManager.h"
#include <math.h>

@implementation LevelsManager

+ (NSInteger)totalLevels {
    return 100;
}

+ (LevelConfig *)configForLevel:(NSInteger)level difficulty:(BBDifficulty)difficulty {
    level = MAX(1, MIN(level, [self totalLevels]));
    LevelConfig *cfg = [LevelConfig new];
    cfg.level = level;
    cfg.difficulty = difficulty;

    uint32_t seed = (uint32_t)(level * 7919 + (NSInteger)difficulty * 104729 + 1337);
    cfg.seed = seed;

    NSInteger base = (difficulty == BBDifficultyEasy) ? 5 : (difficulty == BBDifficultyMedium) ? 7 : 9;
    NSInteger ramp = (level - 1) / 20;
    cfg.initialBubbles = base + ramp + (NSInteger)(BBRandomFloat(&seed) * 2.0);

    NSTimeInterval baseTime = (difficulty == BBDifficultyEasy) ? 150 : (difficulty == BBDifficultyMedium) ? 120 : 90;
    cfg.timeLimit = baseTime - ramp * 6;

    cfg.speedScale = ((difficulty == BBDifficultyEasy) ? 0.85 : (difficulty == BBDifficultyMedium) ? 1.05 : 1.30) + level * 0.0015;
    cfg.sizeScale = (difficulty == BBDifficultyEasy) ? 1.15 : (difficulty == BBDifficultyMedium) ? 1.0 : 0.9;
    cfg.baseHue = BBRandomFloat(&seed);

    NSMutableArray<NSNumber *> *shapes = [NSMutableArray array];
    for (NSInteger i = 0; i < BBShapeCount; i++) [shapes addObject:@(i)];
    for (NSInteger i = BBShapeCount - 1; i > 0; i--) {
        NSInteger j = (NSInteger)(BBNextRandom(&seed) % (uint32_t)(i + 1));
        [shapes exchangeObjectAtIndex:i withObjectAtIndex:j];
    }
    NSInteger shapeCount = MIN(BBShapeCount, 2 + (level / 25) + (NSInteger)difficulty);
    cfg.shapeTypes = [shapes subarrayWithRange:NSMakeRange(0, shapeCount)];

    return cfg;
}

@end
