#import "ShooterNode.h"
#import "CharacterCatalog.h"
#import "BBTheme.h"

static const CGFloat kCharacterScale = 1.25;
static const NSTimeInterval kWalkStrideDuration = 0.11;

@interface ShooterNode ()
@property (nonatomic, strong) SKNode *characterHolder;
@property (nonatomic, strong) SKSpriteNode *character;
@property (nonatomic, assign) NSInteger characterIndex;
@property (nonatomic, assign) NSInteger walkDirection;
@property (nonatomic, strong) SKTexture *idleTexture;
@property (nonatomic, strong) SKTexture *walkATexture;
@property (nonatomic, strong) SKTexture *walkBTexture;
@end

@implementation ShooterNode

- (instancetype)initWithCharacterIndex:(NSInteger)characterIndex {
    self = [super init];
    if (self) {
        _moveSpeed = 440;

        SKSpriteNode *platform = BBSpriteFromBlock(CGSizeMake(92, 34), ^(CGContextRef ctx, CGSize s) {
            CGPoint c = CGPointMake(s.width / 2.0, s.height / 2.0);
            BBDrawGlow(ctx, c, 42, BBHex(0x5AB0FF, 0.42));
            CGRect e = CGRectMake(c.x - 34, c.y - 8, 68, 16);
            CGPathRef p = CGPathCreateWithEllipseInRect(e, NULL);
            BBFillLinearGradient(ctx, p, @[BBHex(0xA9D0FF, 1.0), BBHex(0x4A6BD8, 1.0), BBHex(0x2A3590, 1.0)], NULL,
                                 CGPointMake(c.x, c.y + 8), CGPointMake(c.x, c.y - 8));
            CGContextAddPath(ctx, p);
            CGContextSetStrokeColorWithColor(ctx, BBHex(0xD6E8FF, 0.85).CGColor);
            CGContextSetLineWidth(ctx, 1.8);
            CGContextStrokePath(ctx);
            CGPathRelease(p);
            CGContextSetFillColorWithColor(ctx, BBHex(0xFFFFFF, 0.42).CGColor);
            CGContextFillEllipseInRect(ctx, CGRectMake(c.x - 22, c.y + 1, 44, 4.5));
        });
        platform.position = CGPointMake(0, -35);
        platform.zPosition = 0;
        platform.name = @"platform";
        [self addChild:platform];

        _characterHolder = [SKNode node];
        _characterHolder.position = CGPointMake(0, 10);
        _characterHolder.zPosition = 1;
        _characterHolder.name = @"characterHolder";
        [self addChild:_characterHolder];

        [self setCharacterIndex:characterIndex];
    }
    return self;
}

- (void)setCharacterIndex:(NSInteger)characterIndex {
    _characterIndex = characterIndex;
    self.idleTexture = [CharacterCatalog textureAtIndex:characterIndex pose:BBCharacterPoseIdle];
    self.walkATexture = [CharacterCatalog textureAtIndex:characterIndex pose:BBCharacterPoseWalkA];
    self.walkBTexture = [CharacterCatalog textureAtIndex:characterIndex pose:BBCharacterPoseWalkB];

    [self.characterHolder removeAllChildren];
    SKSpriteNode *character = [SKSpriteNode spriteNodeWithTexture:self.idleTexture
                                                             size:CGSizeMake(BB_CHAR_WIDTH, BB_CHAR_HEIGHT)];
    character.name = @"character";
    character.position = CGPointZero;
    character.yScale = kCharacterScale;
    self.character = character;
    [self.characterHolder addChild:character];
    [self applyPoseAnimation];
}

- (void)setWalkDirection:(NSInteger)direction {
    NSInteger clamped = direction < 0 ? -1 : (direction > 0 ? 1 : 0);
    if (clamped == _walkDirection) return;
    _walkDirection = clamped;
    [self applyPoseAnimation];
}

// Rebuilds the character's running animation for the current walkDirection:
// idle → gentle bob, walking → alternating stride textures (mirrored when moving left).
- (void)applyPoseAnimation {
    SKSpriteNode *ch = self.character;
    if (!ch) return;
    [ch removeActionForKey:@"walk"];
    [ch removeActionForKey:@"bob"];
    ch.position = CGPointZero;

    if (self.walkDirection == 0) {
        ch.xScale = kCharacterScale;
        ch.texture = self.idleTexture;
        [ch runAction:[SKAction repeatActionForever:[SKAction sequence:@[
            [SKAction moveByX:0 y:2.0 duration:0.85],
            [SKAction moveByX:0 y:-2.0 duration:0.85],
        ]]] withKey:@"bob"];
        return;
    }

    ch.xScale = (self.walkDirection < 0) ? -kCharacterScale : kCharacterScale;
    ch.texture = self.walkATexture;
    SKAction *cycle = [SKAction repeatActionForever:[SKAction sequence:@[
        [SKAction setTexture:self.walkATexture],
        [SKAction waitForDuration:kWalkStrideDuration],
        [SKAction setTexture:self.walkBTexture],
        [SKAction waitForDuration:kWalkStrideDuration],
    ]]];
    [ch runAction:cycle withKey:@"walk"];
}

@end
