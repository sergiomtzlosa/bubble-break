#import "ScoreStore.h"

static NSString *const kBBScoresKey = @"BBHighScores";
static const NSUInteger kBBMaxScores = 10;

@implementation ScoreStore

+ (NSArray<NSDictionary *> *)topScores {
    NSArray *stored = [[NSUserDefaults standardUserDefaults] arrayForKey:kBBScoresKey];
    return stored ?: @[];
}

+ (BOOL)addScore:(NSInteger)score
           level:(NSInteger)level
      difficulty:(BBDifficulty)difficulty
       character:(NSString *)characterName {
    if (score <= 0) return NO;

    NSMutableArray<NSDictionary *> *scores = [[self topScores] mutableCopy];
    NSDictionary *entry = @{
        @"score": @(score),
        @"level": @(level),
        @"difficulty": @(difficulty),
        @"character": characterName ?: @"?",
        @"date": [NSDate date],
    };
    [scores addObject:entry];
    [scores sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [b[@"score"] compare:a[@"score"]];
    }];

    while (scores.count > kBBMaxScores) {
        [scores removeLastObject];
    }

    BOOL madeTopTen = [scores containsObject:entry];
    [[NSUserDefaults standardUserDefaults] setObject:scores forKey:kBBScoresKey];
    return madeTopTen;
}

@end
