#import "BubbleNode.h"
#import "BBShapes.h"
#import "BBTheme.h"
#include <math.h>

@implementation BubbleNode

- (instancetype)initWithRadius:(CGFloat)radius
                      shapeType:(NSInteger)shape
                          color:(NSColor *)color
                           tier:(NSInteger)tier
                           seed:(uint32_t)seed {
    self = [super init];
    if (self) {
        _bubbleRadius = radius;
        _shapeType = shape;
        _bubbleColor = color;
        _tier = tier;
        _shapeSeed = seed;
        _velocity = CGVectorMake(0, 0);
        self.name = @"bubble";

        SKSpriteNode *body = [self makeBodySprite];
        body.position = CGPointZero;
        [self addChild:body];
    }
    return self;
}

- (SKSpriteNode *)makeBodySprite {
    CGFloat r = self.bubbleRadius;
    NSInteger shape = self.shapeType;
    uint32_t seed = self.shapeSeed;
    NSColor *color = [self.bubbleColor colorUsingColorSpace:[NSColorSpace sRGBColorSpace]] ?: self.bubbleColor;

    CGFloat pad = r * 0.30;
    CGSize logical = CGSizeMake(ceil((r + pad) * 2.0), ceil((r + pad) * 2.0));

    NSColor *light = BBShade(color, 0.46);
    NSColor *dark = BBShade(color, -0.30);
    NSColor *outline = BBShade(color, -0.60);
    NSColor *rim = BBHex(0xFFFFFF, 0.30);

    SKTexture *tex = BBTextureFromBlock(logical, ^(CGContextRef ctx, CGSize size) {
        CGContextTranslateCTM(ctx, size.width / 2.0, size.height / 2.0);
        CGPathRef path = BBCreateShapePath(shape, r, seed);

        // soft colored halo behind the bubble
        CGContextSaveGState(ctx);
        CGContextSetShadowWithColor(ctx, CGSizeZero, r * 0.22, BBAlpha(color, 0.60).CGColor);
        CGContextAddPath(ctx, path);
        CGContextSetFillColorWithColor(ctx, [color CGColor]);
        CGContextFillPath(ctx);
        CGContextRestoreGState(ctx);

        // body: diagonal sphere shading
        BBFillLinearGradient(ctx, path, @[light, color, BBShade(color, -0.08), dark], NULL,
                             CGPointMake(-r * 0.34, r * 0.50), CGPointMake(r * 0.30, -r * 0.55));

        // all inner effects clipped to the bubble silhouette
        CGContextSaveGState(ctx);
        CGContextAddPath(ctx, path);
        CGContextClip(ctx);

        // soft sheen in the upper-left
        BBFillRadialGradient(ctx, CGPointMake(-r * 0.30, r * 0.36), r * 0.85,
                             @[BBHex(0xFFFFFF, 0.34), BBHex(0xFFFFFF, 0.10), BBHex(0xFFFFFF, 0.0)],
                             NULL);

        // inner rim light
        CGContextSetStrokeColorWithColor(ctx, [rim CGColor]);
        CGContextSetLineWidth(ctx, r * 0.16);
        CGContextAddPath(ctx, path);
        CGContextStrokePath(ctx);

        // specular streak (rotated ellipse)
        CGContextSaveGState(ctx);
        CGContextTranslateCTM(ctx, -r * 0.32, r * 0.40);
        CGContextRotateCTM(ctx, -0.56);
        CGContextSetFillColorWithColor(ctx, BBHex(0xFFFFFF, 0.62).CGColor);
        CGContextFillEllipseInRect(ctx, CGRectMake(-r * 0.27, -r * 0.10, r * 0.54, r * 0.20));
        CGContextRestoreGState(ctx);

        // small specular dot
        CGContextSetFillColorWithColor(ctx, BBHex(0xFFFFFF, 0.82).CGColor);
        CGFloat dr = r * 0.075;
        CGContextFillEllipseInRect(ctx, CGRectMake(r * 0.14 - dr, r * 0.55 - dr, dr * 2.0, dr * 2.0));
        CGContextRestoreGState(ctx);

        // crisp silhouette outline
        CGContextAddPath(ctx, path);
        CGContextSetStrokeColorWithColor(ctx, [outline CGColor]);
        CGContextSetLineWidth(ctx, MAX(2.2, r * 0.06));
        CGContextSetLineJoin(ctx, kCGLineJoinRound);
        CGContextStrokePath(ctx);

        CGPathRelease(path);
    });

    return [SKSpriteNode spriteNodeWithTexture:tex size:logical];
}

- (NSArray<BubbleNode *> *)splitBubble {
    if (self.tier <= 1) return @[];

    CGFloat newRadius = self.bubbleRadius * 0.62;
    NSInteger newTier = self.tier - 1;
    uint32_t s1 = self.shapeSeed * 31u + 7u;
    uint32_t s2 = self.shapeSeed * 17u + 3u;

    BubbleNode *a = [[BubbleNode alloc] initWithRadius:newRadius
                                             shapeType:self.shapeType
                                                 color:self.bubbleColor
                                                  tier:newTier
                                                  seed:s1];
    BubbleNode *b = [[BubbleNode alloc] initWithRadius:newRadius
                                             shapeType:self.shapeType
                                                 color:self.bubbleColor
                                                  tier:newTier
                                                  seed:s2];

    CGFloat speed = hypot(self.velocity.dx, self.velocity.dy);
    if (speed < 60) speed = 160;
    CGFloat newSpeed = speed * 1.06;

    CGVector va = CGVectorMake(-(0.35 * speed) - newSpeed * 0.45, 0.55 * speed + newSpeed * 0.4);
    CGVector vb = CGVectorMake((0.35 * speed) + newSpeed * 0.45, 0.55 * speed + newSpeed * 0.4);
    CGFloat la = hypot(va.dx, va.dy);
    CGFloat lb = hypot(vb.dx, vb.dy);
    if (la > 0) va = CGVectorMake(va.dx / la * newSpeed, va.dy / la * newSpeed);
    if (lb > 0) vb = CGVectorMake(vb.dx / lb * newSpeed, vb.dy / lb * newSpeed);

    a.velocity = va;
    b.velocity = vb;
    return @[a, b];
}

- (void)updateMovementWithDelta:(NSTimeInterval)dt bounds:(CGRect)bounds {
    CGFloat r = self.bubbleRadius;
    CGFloat x = self.position.x + self.velocity.dx * dt;
    CGFloat y = self.position.y + self.velocity.dy * dt;

    if (x - r < CGRectGetMinX(bounds)) {
        x = CGRectGetMinX(bounds) + r;
        self.velocity = CGVectorMake(fabs(self.velocity.dx), self.velocity.dy);
    } else if (x + r > CGRectGetMaxX(bounds)) {
        x = CGRectGetMaxX(bounds) - r;
        self.velocity = CGVectorMake(-fabs(self.velocity.dx), self.velocity.dy);
    }

    if (y + r > CGRectGetMaxY(bounds)) {
        y = CGRectGetMaxY(bounds) - r;
        self.velocity = CGVectorMake(self.velocity.dx, -fabs(self.velocity.dy));
    } else if (y - r < CGRectGetMinY(bounds)) {
        y = CGRectGetMinY(bounds) + r;
        self.velocity = CGVectorMake(self.velocity.dx, fabs(self.velocity.dy));
    }

    self.position = CGPointMake(x, y);
}

@end
