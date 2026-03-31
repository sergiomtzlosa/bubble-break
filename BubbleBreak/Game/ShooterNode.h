#import <SpriteKit/SpriteKit.h>
#import "BBCommon.h"

@interface ShooterNode : SKNode
@property (nonatomic, assign) CGFloat moveSpeed;
@property (nonatomic, assign, readonly) NSInteger walkDirection; // -1 left, 0 idle, +1 right
- (instancetype)initWithCharacterIndex:(NSInteger)characterIndex;
- (void)setCharacterIndex:(NSInteger)characterIndex;
// Switches between the idle texture and the two alternating walk-stride frames.
// Negative direction mirrors the sprite horizontally.
- (void)setWalkDirection:(NSInteger)direction;
@end
