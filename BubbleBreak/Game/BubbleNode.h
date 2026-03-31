#import <SpriteKit/SpriteKit.h>
#import "BBCommon.h"

@interface BubbleNode : SKNode
@property (nonatomic, assign, readonly) CGFloat bubbleRadius;
@property (nonatomic, assign, readonly) NSInteger tier; // 3 large, 2 medium, 1 small
@property (nonatomic, assign, readonly) NSInteger shapeType;
@property (nonatomic, assign, readonly) uint32_t shapeSeed;
@property (nonatomic, strong, readonly) NSColor *bubbleColor;
@property (nonatomic, assign) CGVector velocity;

- (instancetype)initWithRadius:(CGFloat)radius
                      shapeType:(NSInteger)shape
                          color:(NSColor *)color
                           tier:(NSInteger)tier
                           seed:(uint32_t)seed;

- (NSArray<BubbleNode *> *)splitBubble;
- (void)updateMovementWithDelta:(NSTimeInterval)dt bounds:(CGRect)bounds;
@end
