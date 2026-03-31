#import <Foundation/Foundation.h>
#import "BBCommon.h"

@interface ScoreStore : NSObject
+ (NSArray<NSDictionary *> *)topScores;
+ (BOOL)addScore:(NSInteger)score
           level:(NSInteger)level
      difficulty:(BBDifficulty)difficulty
       character:(NSString *)characterName;
@end
