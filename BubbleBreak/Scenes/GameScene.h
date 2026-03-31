#import <SpriteKit/SpriteKit.h>
#import "BBCommon.h"

@interface GameScene : SKScene
- (instancetype)initWithSize:(CGSize)size
                       level:(NSInteger)level
                  difficulty:(BBDifficulty)difficulty
              characterIndex:(NSInteger)characterIndex
                  totalScore:(NSInteger)totalScore;
@end
