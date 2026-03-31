#import "GameScene.h"
#import "BubbleNode.h"
#import "ShooterNode.h"
#import "LevelsManager.h"
#import "LevelConfig.h"
#import "GameSettings.h"
#import "CharacterCatalog.h"
#import "ScoreStore.h"
#import "AudioEngine.h"
#import "HighScoreScene.h"
#import "MainMenuScene.h"
#import "BBShapes.h"
#import "BBTheme.h"
#include <math.h>

typedef NS_ENUM(NSInteger, BBGameState) {
    BBGameStatePlaying = 0,
    BBGameStateLevelCleared,
    BBGameStateGameOver,
    BBGameStateVictory,
    BBGameStatePaused,
};

static uint32_t BBDifficultyTint(BBDifficulty d) {
    switch (d) {
        case BBDifficultyEasy: return 0x2ED3A6u;
        case BBDifficultyMedium: return 0x5B8CFFu;
        default: return 0xFF5A7Au;
    }
}

@interface GameScene ()
@property (nonatomic, assign) NSInteger level;
@property (nonatomic, assign) BBDifficulty difficulty;
@property (nonatomic, assign) NSInteger characterIndex;
@property (nonatomic, assign) NSInteger score;
@property (nonatomic, assign) NSInteger lives;
@property (nonatomic, assign) NSTimeInterval remainingTime;
@property (nonatomic, assign) NSTimeInterval lastUpdateTime;
@property (nonatomic, assign) NSTimeInterval wireCooldown;
@property (nonatomic, assign) NSTimeInterval invulnerableTimer;
@property (nonatomic, assign) BBGameState state;
@property (nonatomic, assign) BOOL scoreSaved;
@property (nonatomic, assign) BOOL keyLeft;
@property (nonatomic, assign) BOOL keyRight;
@property (nonatomic, strong) LevelConfig *config;
@property (nonatomic, strong) ShooterNode *shooter;
@property (nonatomic, strong) NSMutableArray<BubbleNode *> *bubbles;
@property (nonatomic, strong) SKLabelNode *scoreLabel;
@property (nonatomic, strong) SKLabelNode *timeLabel;
@property (nonatomic, strong) SKLabelNode *levelLabel;
@property (nonatomic, strong) SKLabelNode *difficultyLabel;
@property (nonatomic, strong) NSArray<SKSpriteNode *> *heartIcons;
@property (nonatomic, strong) SKNode *overlay;
@end

@implementation GameScene

- (instancetype)initWithSize:(CGSize)size
                       level:(NSInteger)level
                  difficulty:(BBDifficulty)difficulty
              characterIndex:(NSInteger)characterIndex
                  totalScore:(NSInteger)totalScore {
    self = [super initWithSize:size];
    if (self) {
        _level = MAX(1, MIN(level, [LevelsManager totalLevels]));
        _difficulty = difficulty;
        _characterIndex = characterIndex;
        _score = totalScore;
        _lives = 3;
        _bubbles = [NSMutableArray array];
        _config = [LevelsManager configForLevel:_level difficulty:difficulty];
        _remainingTime = _config.timeLimit;
        _state = BBGameStatePlaying;
    }
    return self;
}

- (void)didMoveToView:(SKView *)view {
    [super didMoveToView:view];
    if (self.shooter) return;

    self.backgroundColor = BBHex(0x05081A, 1.0);
    [self buildBackground];
    [self buildHUD];
    [self buildShooter];
    [self spawnBubbles];
    [self applyDebugOverrides];
    [self refreshHUD];

    GameSettings *settings = [GameSettings shared];
    AudioEngine *audio = [AudioEngine shared];
    [audio setMusicMuted:NO];
    [audio setMusicVolume:settings.musicVolume];
    [audio setSFXVolume:settings.sfxVolume];
    [audio startMusicForDifficulty:self.difficulty];

    NSArray<NSString *> *args = [[NSProcessInfo processInfo] arguments];
    if ([args containsObject:@"--demo"]) {
        __weak typeof(self) weakSelf = self;
        [self runAction:[SKAction repeatActionForever:[SKAction sequence:@[
            [SKAction waitForDuration:0.25],
            [SKAction runBlock:^{
                [weakSelf demoStep];
            }],
        ]]]];
    }
}

#pragma mark - Construction

- (void)buildBackground {
    CGSize size = self.size;
    CGFloat w = size.width;
    SKNode *bg = BBMakeSpaceBackground(size, NO, 77123u);
    bg.zPosition = -100;
    [self addChild:bg];

    SKSpriteNode *v = BBVignetteSprite(size);
    v.position = CGPointMake(w / 2.0, size.height / 2.0);
    v.zPosition = 1.5;
    [self addChild:v];

    // glowing neon floor line
    SKSpriteNode *floorNode = BBSpriteFromBlock(CGSizeMake(w, 30), ^(CGContextRef ctx, CGSize s) {
        CGPathRef gr = CGPathCreateWithRect(CGRectMake(0, 0, s.width, 30), NULL);
        CGFloat locs[3] = {0.0, 0.53, 1.0};
        BBFillLinearGradient(ctx, gr, @[BBHex(0x5BA8FF, 0.0), BBHex(0x6AA0FF, 0.22), BBHex(0x6AA0FF, 0.0)], locs,
                             CGPointMake(0, 0), CGPointMake(0, 30));
        CGPathRelease(gr);
        CGPathRef lp = CGPathCreateWithRect(CGRectMake(0, 14.5, s.width, 2.6), NULL);
        BBFillLinearGradient(ctx, lp, @[BBHex(0x4FC3FF, 0.55), BBHex(0x9B6BFF, 0.90), BBHex(0xFF6FB5, 0.55)], NULL,
                             CGPointMake(0, 0), CGPointMake(s.width, 0));
        CGPathRelease(lp);
    });
    floorNode.position = CGPointMake(w / 2.0, BB_FLOOR_Y);
    floorNode.zPosition = 2;
    floorNode.name = @"floorLine";
    [self addChild:floorNode];
}

- (SKLabelNode *)hudCaption:(NSString *)text rightAligned:(BOOL)right {
    SKLabelNode *label = [SKLabelNode labelNodeWithFontNamed:BB_FONT_DEMI];
    label.verticalAlignmentMode = SKLabelVerticalAlignmentModeCenter;
    label.horizontalAlignmentMode = right ? SKLabelHorizontalAlignmentModeRight : SKLabelHorizontalAlignmentModeLeft;
    NSFont *font = [NSFont fontWithName:BB_FONT_DEMI size:11.5] ?: [NSFont boldSystemFontOfSize:11.5];
    label.attributedText = [[NSAttributedString alloc] initWithString:text attributes:@{
        NSFontAttributeName: font,
        NSForegroundColorAttributeName: BBHex(0x8FA7D8, 1.0),
        NSKernAttributeName: @1.8,
    }];
    return label;
}

- (void)buildHUD {
    CGSize size = self.size;
    CGFloat w = size.width, h = size.height;

    SKSpriteNode *bar = BBSpriteFromBlock(CGSizeMake(w, 88), ^(CGContextRef ctx, CGSize s) {
        CGRect barRect = CGRectMake(0, 18, s.width, 70);
        CGPathRef barPath = CGPathCreateWithRect(barRect, NULL);
        BBFillLinearGradient(ctx, barPath, @[BBHex(0x1D2A5C, 0.98), BBHex(0x0F173C, 0.97), BBHex(0x080C20, 0.98)],
                             NULL, CGPointMake(0, 88), CGPointMake(0, 18));
        CGPathRelease(barPath);
        BBDrawGlow(ctx, CGPointMake(s.width / 2.0, 88), 320, BBHex(0x5B8CFF, 0.22));
        CGContextSetFillColorWithColor(ctx, BBHex(0xFFFFFF, 0.10).CGColor);
        CGContextFillRect(ctx, CGRectMake(0, 86, s.width, 1.5));

        // neon bottom edge
        CGPathRef linePath = CGPathCreateWithRect(CGRectMake(0, 16.5, s.width, 3.0), NULL);
        BBFillLinearGradient(ctx, linePath,
                             @[BBHex(0x4FC3FF, 0.90), BBHex(0x9B6BFF, 0.90), BBHex(0xFF6FB5, 0.90), BBHex(0xFFD66B, 0.90)],
                             NULL, CGPointMake(0, 0), CGPointMake(s.width, 0));
        CGPathRelease(linePath);

        // glow seeping downward from the bar
        CGPathRef glowRect = CGPathCreateWithRect(CGRectMake(0, 0, s.width, 17), NULL);
        BBFillLinearGradient(ctx, glowRect, @[BBHex(0x5BA8FF, 0.30), BBHex(0x5BA8FF, 0.0)], NULL,
                             CGPointMake(0, 17), CGPointMake(0, 0));
        CGPathRelease(glowRect);
    });
    bar.position = CGPointMake(w / 2.0, h - 44.0);
    bar.zPosition = 50;
    bar.name = @"hudBar";
    [self addChild:bar];

    // score block
    SKLabelNode *scoreCaption = [self hudCaption:@"SCORE" rightAligned:NO];
    scoreCaption.position = CGPointMake(28, h - 21);
    scoreCaption.zPosition = 52;
    [self addChild:scoreCaption];

    self.scoreLabel = BBMakeLabel(BB_FONT_HEAVY, 25, BBHex(0xFFE08A, 1.0));
    self.scoreLabel.horizontalAlignmentMode = SKLabelHorizontalAlignmentModeLeft;
    self.scoreLabel.position = CGPointMake(28, h - 46);
    self.scoreLabel.zPosition = 52;
    self.scoreLabel.name = @"scoreLabel";
    [self addChild:self.scoreLabel];

    // lives block
    SKLabelNode *livesCaption = [self hudCaption:@"LIVES" rightAligned:NO];
    livesCaption.position = CGPointMake(238, h - 21);
    livesCaption.zPosition = 52;
    [self addChild:livesCaption];

    NSMutableArray<SKSpriteNode *> *hearts = [NSMutableArray array];
    for (NSInteger i = 0; i < 3; i++) {
        SKSpriteNode *heart = BBHeartSprite(10.5, YES);
        heart.position = CGPointMake(249 + i * 30, h - 46);
        heart.zPosition = 52;
        [self addChild:heart];
        [hearts addObject:heart];
    }
    self.heartIcons = hearts;

    // center: level + difficulty chip
    self.levelLabel = BBMakeLabel(BB_FONT_HEAVY, 23, BBHex(0xF6FAFF, 1.0));
    self.levelLabel.position = CGPointMake(w / 2.0, h - 24);
    self.levelLabel.zPosition = 52;
    self.levelLabel.name = @"levelLabel";
    [self addChild:self.levelLabel];

    uint32_t tint = BBDifficultyTint(self.difficulty);
    CGSize chipSize = CGSizeMake(196, 24);
    SKTexture *chipTex = BBPillTexture(chipSize, 12, BBShade(BBHex(tint, 1.0), 0.28), BBHex(tint, 1.0), BBHex(0xFFFFFF, 0.55));
    SKSpriteNode *chip = [SKSpriteNode spriteNodeWithTexture:chipTex size:chipSize];
    chip.position = CGPointMake(w / 2.0, h - 52);
    chip.zPosition = 52;
    chip.name = @"difficultyChip";
    [self addChild:chip];

    self.difficultyLabel = BBMakeLabel(BB_FONT_HEAVY, 11.5, BBHex(0x0A1026, 0.95));
    self.difficultyLabel.position = CGPointMake(w / 2.0, h - 52.5);
    self.difficultyLabel.zPosition = 53;
    self.difficultyLabel.name = @"difficultyLabel";
    [self addChild:self.difficultyLabel];

    // time block
    SKLabelNode *timeCaption = [self hudCaption:@"TIME" rightAligned:YES];
    timeCaption.position = CGPointMake(w - 28, h - 21);
    timeCaption.zPosition = 52;
    [self addChild:timeCaption];

    self.timeLabel = BBMakeLabel(BB_FONT_HEAVY, 25, BBHex(0xFFE08A, 1.0));
    self.timeLabel.horizontalAlignmentMode = SKLabelHorizontalAlignmentModeRight;
    self.timeLabel.position = CGPointMake(w - 28, h - 46);
    self.timeLabel.zPosition = 52;
    self.timeLabel.name = @"timeLabel";
    [self addChild:self.timeLabel];

    // pause hint, centered in the gap between the difficulty chip and the TIME block
    BBLayoutControlHints(self, @[
        @{@"name": @"hudPause", @"keys": @[@"P"], @"label": @"PAUSE"},
    ], 770, h - 52, 11, 11, 52);
}

- (void)buildShooter {
    self.shooter = [[ShooterNode alloc] initWithCharacterIndex:self.characterIndex];
    self.shooter.position = CGPointMake(self.size.width / 2.0, 59);
    self.shooter.zPosition = 5;
    self.shooter.name = @"shooter";
    [self addChild:self.shooter];
}

- (void)spawnBubbles {
    uint32_t seed = self.config.seed ^ 0xB00B1E5u;
    CGFloat playTop = self.size.height - BB_HUD_HEIGHT - 46;
    CGFloat sizeScale = self.config.sizeScale;
    CGFloat baseSpeed = 150.0 * self.config.speedScale;

    for (NSInteger i = 0; i < self.config.initialBubbles; i++) {
        CGFloat radius = 40.0 * sizeScale;
        NSInteger shape = [self.config.shapeTypes[i % self.config.shapeTypes.count] integerValue];
        CGFloat hue = fmod(self.config.baseHue + i * 0.11, 1.0);
        CGFloat sat = 0.62 + (NSInteger)self.difficulty * 0.10;
        CGFloat bri = 1.0 - (NSInteger)self.difficulty * 0.06;
        NSColor *color = [NSColor colorWithCalibratedHue:hue saturation:sat brightness:bri alpha:1.0];

        CGPoint pos = CGPointMake(self.size.width / 2.0, playTop - 60);
        BOOL ok = NO;
        for (int attempt = 0; attempt < 40 && !ok; attempt++) {
            CGFloat x = 70 + BBRandomFloat(&seed) * (self.size.width - 140);
            CGFloat y = 200 + BBRandomFloat(&seed) * (playTop - 200);
            pos = CGPointMake(x, y);
            ok = YES;
            for (BubbleNode *other in self.bubbles) {
                if (hypot(other.position.x - x, other.position.y - y) < other.bubbleRadius + radius + 10) {
                    ok = NO;
                    break;
                }
            }
        }

        BubbleNode *bubble = [[BubbleNode alloc] initWithRadius:radius
                                                      shapeType:shape
                                                          color:color
                                                           tier:3
                                                           seed:seed + (uint32_t)i * 977u];
        bubble.position = pos;
        CGFloat angle = (30.0 + BBRandomFloat(&seed) * 120.0) * M_PI / 180.0;
        CGFloat speed = baseSpeed * (0.9 + BBRandomFloat(&seed) * 0.2);
        bubble.velocity = CGVectorMake(cos(angle) * speed, sin(angle) * speed);
        bubble.zPosition = 3;
        [self addChild:bubble];
        [self.bubbles addObject:bubble];

        // soft pop-in
        bubble.xScale = 0.55;
        bubble.yScale = 0.55;
        bubble.alpha = 0.0;
        [bubble runAction:[SKAction group:@[
            [SKAction scaleTo:1.0 duration:0.28],
            [SKAction fadeInWithDuration:0.20],
        ]]];
    }
}

#pragma mark - Debug hooks

- (void)demoStep {
    if (self.state != BBGameStatePlaying) return;
    self.invulnerableTimer = 1.0e9;
    BubbleNode *lowest = nil;
    for (BubbleNode *bubble in self.bubbles) {
        if (!lowest || bubble.position.y < lowest.position.y) lowest = bubble;
    }
    if (!lowest) return;
    CGFloat x = BBClamp(lowest.position.x, 40, self.size.width - 40);
    self.shooter.position = CGPointMake(x, self.shooter.position.y);
    [self fireWire];
}

- (void)applyDebugOverrides {
    NSArray<NSString *> *args = [[NSProcessInfo processInfo] arguments];
    NSUInteger ti = [args indexOfObject:@"--time"];
    if (ti != NSNotFound && ti + 1 < args.count) {
        self.remainingTime = MAX(0.5, [args[ti + 1] doubleValue]);
    }
    NSUInteger si = [args indexOfObject:@"--score"];
    if (si != NSNotFound && si + 1 < args.count) {
        self.score = MAX(0, [args[si + 1] integerValue]);
    }
}

#pragma mark - Update

- (void)update:(NSTimeInterval)currentTime {
    if (self.lastUpdateTime == 0) {
        self.lastUpdateTime = currentTime;
        return;
    }
    NSTimeInterval dt = currentTime - self.lastUpdateTime;
    self.lastUpdateTime = currentTime;
    if (dt <= 0) return;
    dt = MIN(dt, 1.0 / 30.0);

    // Paused: freeze the timer, cooldowns and every bubble; nothing advances until resume.
    if (self.state == BBGameStatePaused) {
        [self.shooter setWalkDirection:0];
        return;
    }

    if (self.wireCooldown > 0) self.wireCooldown -= dt;
    if (self.invulnerableTimer > 0) self.invulnerableTimer -= dt;

    if (self.state != BBGameStatePlaying) {
        [self.shooter setWalkDirection:0];
        return;
    }

    self.remainingTime -= dt;
    if (self.remainingTime <= 0) {
        self.remainingTime = 0;
        [self refreshHUD];
        [self gameOver];
        return;
    }

    NSInteger dir = 0;
    if (self.keyLeft) dir -= 1;
    if (self.keyRight) dir += 1;
    [self.shooter setWalkDirection:dir];
    if (dir != 0) {
        CGFloat half = 34;
        CGFloat x = self.shooter.position.x + dir * self.shooter.moveSpeed * dt;
        self.shooter.position = CGPointMake(BBClamp(x, half + 10, self.size.width - half - 10), self.shooter.position.y);
    }

    CGRect playfield = CGRectMake(0, BB_FLOOR_Y, self.size.width,
                                  self.size.height - BB_HUD_HEIGHT - 10 - BB_FLOOR_Y);
    for (BubbleNode *bubble in [self.bubbles copy]) {
        [bubble updateMovementWithDelta:dt bounds:playfield];

        if (self.invulnerableTimer <= 0) {
            CGPoint player = CGPointMake(self.shooter.position.x, self.shooter.position.y + 10);
            CGFloat dist = hypot(bubble.position.x - player.x, bubble.position.y - player.y);
            if (dist < bubble.bubbleRadius + 18) {
                [self playerHitByBubble:bubble];
                if (self.state != BBGameStatePlaying) break;
            }
        }
    }

    [self refreshHUD];
}

- (void)refreshHUD {
    self.scoreLabel.text = [NSString stringWithFormat:@"%06ld", (long)self.score];
    self.levelLabel.text = [NSString stringWithFormat:@"LEVEL %02ld / %ld",
                            (long)self.level, (long)[LevelsManager totalLevels]];
    self.difficultyLabel.text = [NSString stringWithFormat:@"%@  ·  %@",
                                 BBDifficultyName(self.difficulty),
                                 [[CharacterCatalog nameAtIndex:self.characterIndex] uppercaseString]];
    self.timeLabel.text = BBFormatTime(self.remainingTime);

    BOOL low = (self.remainingTime <= 15.0 && self.state == BBGameStatePlaying);
    if (low) {
        self.timeLabel.fontColor = BBHex(0xFF5A72, 1.0);
        if (![self.timeLabel actionForKey:@"lowTimePulse"]) {
            [self.timeLabel runAction:[SKAction repeatActionForever:[SKAction sequence:@[
                [SKAction scaleTo:1.12 duration:0.35],
                [SKAction scaleTo:1.0 duration:0.35],
            ]]] withKey:@"lowTimePulse"];
        }
    } else {
        self.timeLabel.fontColor = BBHex(0xFFE08A, 1.0);
        if ([self.timeLabel actionForKey:@"lowTimePulse"]) {
            [self.timeLabel removeActionForKey:@"lowTimePulse"];
            self.timeLabel.xScale = 1.0;
            self.timeLabel.yScale = 1.0;
        }
    }

    for (NSInteger i = 0; i < (NSInteger)self.heartIcons.count; i++) {
        self.heartIcons[i].alpha = (i < self.lives) ? 1.0 : 0.20;
    }
}

#pragma mark - Shooting

- (void)fireWire {
    if (self.state != BBGameStatePlaying || self.wireCooldown > 0) return;
    self.wireCooldown = 0.20;

    CGPoint start = CGPointMake(self.shooter.position.x, self.shooter.position.y + 60);
    CGPoint end = CGPointMake(start.x, self.size.height - BB_HUD_HEIGHT - 8);
    BubbleNode *target = [self bubbleIntersectingFrom:start to:end];
    if (target) {
        CGFloat stopY = target.position.y - target.bubbleRadius + 2;
        if (stopY > start.y) end.y = stopY;
    }

    [self drawWireFrom:start to:end];
    [[AudioEngine shared] playSFX:BBSFXShoot];
    if (target) [self hitBubble:target];
}

- (BubbleNode *)bubbleIntersectingFrom:(CGPoint)a to:(CGPoint)b {
    BubbleNode *best = nil;
    CGFloat bestY = CGFLOAT_MAX;
    CGFloat lo = MIN(a.y, b.y);
    CGFloat hi = MAX(a.y, b.y);
    for (BubbleNode *bubble in self.bubbles) {
        CGPoint p = bubble.position;
        CGFloat closestY = BBClamp(p.y, lo, hi);
        CGFloat dx = p.x - a.x;
        CGFloat dy = p.y - closestY;
        if (hypot(dx, dy) <= bubble.bubbleRadius && p.y < bestY) {
            best = bubble;
            bestY = p.y;
        }
    }
    return best;
}

- (void)drawWireFrom:(CGPoint)a to:(CGPoint)b {
    CGMutablePathRef path = CGPathCreateMutable();
    CGPathMoveToPoint(path, NULL, a.x, a.y);
    CGPathAddLineToPoint(path, NULL, b.x, b.y);

    SKShapeNode *glowLine = [SKShapeNode shapeNodeWithPath:path];
    glowLine.strokeColor = BBHex(0x5FD0FF, 0.30);
    glowLine.lineWidth = 11.0;
    glowLine.zPosition = 7;
    [self addChild:glowLine];

    SKShapeNode *midLine = [SKShapeNode shapeNodeWithPath:path];
    midLine.strokeColor = BBHex(0xA5ECFF, 0.95);
    midLine.lineWidth = 4.5;
    midLine.zPosition = 8;
    [self addChild:midLine];

    SKShapeNode *coreLine = [SKShapeNode shapeNodeWithPath:path];
    coreLine.strokeColor = BBHex(0xFFFFFF, 1.0);
    coreLine.lineWidth = 1.8;
    coreLine.zPosition = 8;
    [self addChild:coreLine];
    CGPathRelease(path);

    SKSpriteNode *hookGlow = BBGlowSprite(20, BBHex(0x8FE6FF, 0.95));
    hookGlow.position = b;
    hookGlow.zPosition = 8;
    [self addChild:hookGlow];

    SKShapeNode *hook = [SKShapeNode shapeNodeWithCircleOfRadius:3.8];
    hook.fillColor = BBHex(0xFFFFFF, 1.0);
    hook.strokeColor = BBHex(0xBFEFFF, 0.9);
    hook.lineWidth = 1.5;
    hook.position = b;
    hook.zPosition = 9;
    [self addChild:hook];

    SKAction *fade = [SKAction fadeOutWithDuration:0.15];
    for (SKNode *n in @[glowLine, midLine, coreLine]) {
        [n runAction:[SKAction sequence:@[fade, [SKAction removeFromParent]]]];
    }
    [hookGlow runAction:[SKAction sequence:@[[SKAction waitForDuration:0.05], fade, [SKAction removeFromParent]]]];
    [hook runAction:[SKAction sequence:@[[SKAction waitForDuration:0.05], fade, [SKAction removeFromParent]]]];
}

- (void)hitBubble:(BubbleNode *)bubble {
    if (![self.bubbles containsObject:bubble]) return;

    NSInteger tier = bubble.tier;
    NSInteger points = (tier == 3 ? 10 : (tier == 2 ? 20 : 50)) * ((NSInteger)self.difficulty + 1);
    self.score += points;

    if (tier <= 1) {
        [self spawnPopBurstAt:bubble.position color:bubble.bubbleColor radius:bubble.bubbleRadius];
        [bubble removeFromParent];
        [self.bubbles removeObject:bubble];
        [[AudioEngine shared] playSFX:BBSFXPop];
    } else {
        NSArray<BubbleNode *> *children = [bubble splitBubble];
        CGPoint origin = bubble.position;
        [bubble removeFromParent];
        [self.bubbles removeObject:bubble];
        [self spawnSplitBurstAt:origin color:bubble.bubbleColor radius:bubble.bubbleRadius];

        NSInteger idx = 0;
        for (BubbleNode *child in children) {
            CGFloat offset = (idx == 0 ? -1.0 : 1.0) * child.bubbleRadius * 0.7;
            child.position = CGPointMake(origin.x + offset, origin.y);
            child.zPosition = 3;
            [self addChild:child];
            [self.bubbles addObject:child];
            child.xScale = 0.5;
            child.yScale = 0.5;
            [child runAction:[SKAction sequence:@[
                [SKAction scaleTo:1.12 duration:0.10],
                [SKAction scaleTo:1.0 duration:0.08],
            ]]];
            idx++;
        }
        [[AudioEngine shared] playSFX:BBSFXSplit];
    }

    [self refreshHUD];
    [self checkLevelCleared];
}

#pragma mark - Effects

- (void)spawnRingAt:(CGPoint)position radius:(CGFloat)radius color:(NSColor *)color duration:(NSTimeInterval)duration lineWidth:(CGFloat)lineWidth {
    SKShapeNode *ring = [SKShapeNode shapeNodeWithCircleOfRadius:MAX(4.0, radius)];
    ring.fillColor = [NSColor clearColor];
    ring.strokeColor = color;
    ring.lineWidth = lineWidth;
    ring.position = position;
    ring.zPosition = 6;
    ring.xScale = 0.55;
    ring.yScale = 0.55;
    [self addChild:ring];
    [ring runAction:[SKAction sequence:@[
        [SKAction group:@[
            [SKAction scaleTo:1.55 duration:duration],
            [SKAction fadeOutWithDuration:duration],
        ]],
        [SKAction removeFromParent],
    ]]];
}

- (void)spawnPopBurstAt:(CGPoint)position color:(NSColor *)color radius:(CGFloat)radius {
    [self spawnRingAt:position radius:radius * 0.85 color:BBAlpha(BBShade(color, 0.30), 0.95) duration:0.28 lineWidth:3.5];
    [self spawnRingAt:position radius:radius * 0.55 color:BBHex(0xFFFFFF, 0.85) duration:0.20 lineWidth:2.0];
    [self spawnPopParticlesAt:position color:color radius:radius count:14];
}

- (void)spawnSplitBurstAt:(CGPoint)position color:(NSColor *)color radius:(CGFloat)radius {
    [self spawnRingAt:position radius:radius * 0.55 color:BBAlpha(BBShade(color, 0.30), 0.80) duration:0.22 lineWidth:2.5];
    [self spawnPopParticlesAt:position color:color radius:radius count:7];
}

- (void)spawnPopParticlesAt:(CGPoint)position color:(NSColor *)color radius:(CGFloat)radius count:(NSInteger)count {
    uint32_t seed = (uint32_t)(position.x * 13 + position.y * 7 + count * 101);
    NSColor *sparkColor = BBShade(color, 0.35);
    for (NSInteger i = 0; i < count; i++) {
        CGFloat pr = 4.0 + BBRandomFloat(&seed) * (radius * 0.20);
        SKSpriteNode *p = BBGlowSprite(pr, BBAlpha(sparkColor, 0.95));
        p.position = position;
        p.zPosition = 6;
        [self addChild:p];

        CGFloat angle = BBRandomFloat(&seed) * M_PI * 2.0;
        CGFloat dist = radius * (0.7 + BBRandomFloat(&seed) * 1.3);
        SKAction *move = [SKAction moveByX:cos(angle) * dist y:sin(angle) * dist duration:0.38];
        SKAction *fade = [SKAction fadeOutWithDuration:0.38];
        SKAction *shrink = [SKAction scaleTo:0.3 duration:0.38];
        [p runAction:[SKAction sequence:@[[SKAction group:@[move, fade, shrink]], [SKAction removeFromParent]]]];
    }
}

#pragma mark - State transitions

- (void)playerHitByBubble:(BubbleNode *)bubble {
    [bubble removeFromParent];
    [self.bubbles removeObject:bubble];
    [self spawnPopBurstAt:bubble.position color:bubble.bubbleColor radius:bubble.bubbleRadius];

    self.lives -= 1;
    [[AudioEngine shared] playSFX:BBSFXHurt];
    [self refreshHUD];

    if (self.lives <= 0) {
        [self gameOver];
        return;
    }

    self.invulnerableTimer = 2.0;
    [self.shooter removeAllActions];
    self.shooter.alpha = 1.0;
    [self.shooter runAction:[SKAction repeatAction:[SKAction sequence:@[
        [SKAction fadeAlphaTo:0.25 duration:0.1],
        [SKAction fadeAlphaTo:1.0 duration:0.1],
    ]] count:8]];

    [self checkLevelCleared];
}

- (void)checkLevelCleared {
    if (self.state != BBGameStatePlaying) return;
    if (self.bubbles.count > 0) return;
    if (self.level >= [LevelsManager totalLevels]) {
        [self victory];
    } else {
        [self levelCleared];
    }
}

- (void)pauseGame {
    if (self.state != BBGameStatePlaying) return;
    self.state = BBGameStatePaused;
    self.keyLeft = NO;
    self.keyRight = NO;
    [self.shooter setWalkDirection:0];
    [[AudioEngine shared] setMusicMuted:YES];
    [[AudioEngine shared] playSFX:BBSFXSelect];
    [self refreshHUD];
    [self showOverlayWithTitle:@"PAUSED"
                      subtitle:[NSString stringWithFormat:@"Level %02ld / %ld   ·   Score   %06ld\nTimer and bubbles are frozen",
                                (long)self.level, (long)[LevelsManager totalLevels], (long)self.score]
                        prompt:@"P / ESC  resume      Q  quit to menu"
                        danger:NO];
}

- (void)resumeGame {
    if (self.state != BBGameStatePaused) return;
    self.state = BBGameStatePlaying;
    [self.overlay removeFromParent];
    self.overlay = nil;
    self.keyLeft = NO;
    self.keyRight = NO;
    [[AudioEngine shared] setMusicMuted:NO];
    [[AudioEngine shared] playSFX:BBSFXSelect];
    [self refreshHUD];
}

- (void)quitToMenuFromPause {
    if (self.state != BBGameStatePaused) return;
    [[AudioEngine shared] playSFX:BBSFXBack];
    [self returnToMenu];
}

- (void)levelCleared {
    self.state = BBGameStateLevelCleared;
    [self.shooter setWalkDirection:0];
    NSInteger bonus = (NSInteger)self.remainingTime * 5 * ((NSInteger)self.difficulty + 1);
    self.score += bonus;
    [[AudioEngine shared] playSFX:BBSFXWin];
    [self refreshHUD];
    [self showOverlayWithTitle:@"LEVEL CLEARED!"
                      subtitle:[NSString stringWithFormat:@"Time bonus   +%ld\nScore   %06ld",
                                (long)bonus, (long)self.score]
                        prompt:@"Press ENTER to continue"
                        danger:NO];
}

- (void)gameOver {
    if (self.state == BBGameStateGameOver) return;
    self.state = BBGameStateGameOver;
    [self.shooter setWalkDirection:0];
    [[AudioEngine shared] stopMusic];
    [[AudioEngine shared] playSFX:BBSFXLose];
    [self saveScoreIfNeeded];
    [self showOverlayWithTitle:@"GAME OVER"
                      subtitle:[NSString stringWithFormat:@"Final score   %06ld\nReached level %ld",
                                (long)self.score, (long)self.level]
                        prompt:@"ENTER  high scores      ESC  menu"
                        danger:YES];
}

- (void)victory {
    if (self.state == BBGameStateVictory) return;
    self.state = BBGameStateVictory;
    [self.shooter setWalkDirection:0];
    [[AudioEngine shared] stopMusic];
    [[AudioEngine shared] playSFX:BBSFXWin];
    [self saveScoreIfNeeded];
    [self showOverlayWithTitle:@"ALL 100 LEVELS CLEARED!"
                      subtitle:[NSString stringWithFormat:@"You are a bubble breaking legend!\nFinal score   %06ld",
                                (long)self.score]
                        prompt:@"Press ENTER for high scores"
                        danger:NO];
}

- (void)saveScoreIfNeeded {
    if (self.scoreSaved) return;
    self.scoreSaved = YES;
    [ScoreStore addScore:self.score
                   level:self.level
              difficulty:self.difficulty
               character:[CharacterCatalog nameAtIndex:self.characterIndex]];
}

- (void)showOverlayWithTitle:(NSString *)title
                    subtitle:(NSString *)subtitle
                      prompt:(NSString *)prompt
                      danger:(BOOL)danger {
    [self.overlay removeFromParent];
    CGSize size = self.size;
    CGPoint center = CGPointMake(size.width / 2.0, size.height / 2.0);

    SKNode *overlay = [SKNode node];
    overlay.zPosition = 100;
    overlay.name = @"overlay";

    SKShapeNode *dim = [SKShapeNode shapeNodeWithRectOfSize:size];
    dim.fillColor = BBHex(0x02030A, 0.70);
    dim.strokeColor = [NSColor clearColor];
    dim.position = center;
    dim.zPosition = 0;
    dim.name = @"overlayDim";
    [overlay addChild:dim];

    SKNode *box = [SKNode node];
    box.position = center;
    box.zPosition = 1; // keep the panel and all text above the dimming layer
    box.name = @"overlayBox";
    [overlay addChild:box];

    NSColor *accent = danger ? BBHex(0xFF4D6E, 0.42) : BBHex(0xFFB43C, 0.42);
    SKSpriteNode *glow = BBGlowSprite(220, accent);
    glow.xScale = 1.95;
    glow.yScale = 0.80;
    glow.zPosition = -1;
    [box addChild:glow];

    CGSize panelSize = CGSizeMake(680, 300);
    SKSpriteNode *panel = BBPanelSprite(panelSize, 28);
    panel.name = @"overlayPanel";
    [box addChild:panel];

    NSArray<NSColor *> *titleColors = danger
        ? @[BBHex(0xFFE3E8, 1.0), BBHex(0xFF8FA5, 1.0), BBHex(0xE03A5E, 1.0)]
        : @[BBHex(0xFFFBE6, 1.0), BBHex(0xFFDD75, 1.0), BBHex(0xF29A1E, 1.0)];
    NSColor *titleGlow = danger ? BBHex(0xFF4D6E, 0.85) : BBHex(0xFFB43C, 0.85);
    SKSpriteNode *titleSprite = BBGradientTitleSprite(title, 38, titleColors, titleGlow);
    titleSprite.position = CGPointMake(0, 90);
    titleSprite.zPosition = 2;
    titleSprite.name = @"overlayTitle";
    [box addChild:titleSprite];

    NSArray<NSString *> *lines = [subtitle componentsSeparatedByString:@"\n"];
    CGFloat y = 26;
    for (NSString *line in lines) {
        SKLabelNode *l = BBMakeLabel(BB_FONT_MEDIUM, 19, BBHex(0xC9D8F2, 1.0));
        l.text = line;
        l.position = CGPointMake(0, y);
        l.zPosition = 2;
        l.name = @"overlayLine";
        [box addChild:l];
        y -= 27;
    }

    CGFloat promptFont = 14.5;
    CGSize textSize = BBMeasureText(prompt, BB_FONT_BOLD, promptFont);
    CGSize pillSize = CGSizeMake(ceil(textSize.width) + 64, 40);
    NSColor *pillTop = danger ? BBHex(0x5A2233, 0.96) : BBHex(0x5A4516, 0.96);
    NSColor *pillBottom = danger ? BBHex(0x2A0E1A, 0.97) : BBHex(0x2A1E08, 0.97);
    NSColor *pillBorder = danger ? BBHex(0xFF8FA5, 0.9) : BBHex(0xFFD66B, 0.9);
    SKTexture *pillTex = BBPillTexture(pillSize, pillSize.height / 2.0, pillTop, pillBottom, pillBorder);
    SKSpriteNode *pill = [SKSpriteNode spriteNodeWithTexture:pillTex size:pillSize];
    pill.position = CGPointMake(0, -96);
    pill.zPosition = 2;
    [box addChild:pill];

    SKLabelNode *promptLabel = BBMakeLabel(BB_FONT_BOLD, promptFont, danger ? BBHex(0xFFD3DC, 1.0) : BBHex(0xFFE9A8, 1.0));
    promptLabel.text = prompt;
    promptLabel.position = CGPointMake(0, -96.5);
    promptLabel.zPosition = 3;
    promptLabel.name = @"overlayPrompt";
    [box addChild:promptLabel];

    box.xScale = 0.86;
    box.yScale = 0.86;
    box.alpha = 0.0;
    [box runAction:[SKAction group:@[
        [SKAction fadeInWithDuration:0.16],
        [SKAction sequence:@[[SKAction scaleTo:1.03 duration:0.16], [SKAction scaleTo:1.0 duration:0.10]]],
    ]]];

    [self addChild:overlay];
    self.overlay = overlay;
}

- (void)advanceToNextLevel {
    GameScene *next = [[GameScene alloc] initWithSize:self.size
                                                level:self.level + 1
                                           difficulty:self.difficulty
                                       characterIndex:self.characterIndex
                                           totalScore:self.score];
    next.scaleMode = SKSceneScaleModeResizeFill;
    [[AudioEngine shared] startMusicForDifficulty:self.difficulty];
    [self.view presentScene:next transition:[SKTransition crossFadeWithDuration:0.35]];
}

- (void)goToHighScores {
    HighScoreScene *next = [[HighScoreScene alloc] initWithSize:self.size];
    next.scaleMode = SKSceneScaleModeResizeFill;
    [self.view presentScene:next transition:[SKTransition crossFadeWithDuration:0.35]];
}

- (void)returnToMenu {
    [[AudioEngine shared] setMusicMuted:NO];
    MainMenuScene *next = [[MainMenuScene alloc] initWithSize:self.size];
    next.scaleMode = SKSceneScaleModeResizeFill;
    [self.view presentScene:next transition:[SKTransition crossFadeWithDuration:0.35]];
}

#pragma mark - Input

- (void)keyDown:(NSEvent *)event {
    unsigned short code = event.keyCode;

    if (self.state == BBGameStatePaused) {
        switch (code) {
            case 35: // P
            case 53: // ESC
            case 36: // Return
            case 49: // Space
                [self resumeGame];
                break;
            case 12: // Q
            case 46: // M
                [self quitToMenuFromPause];
                break;
            default:
                break;
        }
        return;
    }

    if (self.state == BBGameStatePlaying) {
        switch (code) {
            case 123:
            case 0:
                self.keyLeft = YES;
                break;
            case 124:
            case 2:
                self.keyRight = YES;
                break;
            case 49:
                [self fireWire];
                break;
            case 35: // P
            case 53: // ESC
                [self pauseGame];
                break;
            default:
                break;
        }
        return;
    }

    // Result overlays (level cleared / game over / victory)
    switch (code) {
        case 36:
            if (self.state == BBGameStateLevelCleared) [self advanceToNextLevel];
            else if (self.state == BBGameStateGameOver || self.state == BBGameStateVictory) [self goToHighScores];
            break;
        case 53:
            [self returnToMenu];
            break;
        default:
            break;
    }
}

- (void)keyUp:(NSEvent *)event {
    switch (event.keyCode) {
        case 123:
        case 0:
            self.keyLeft = NO;
            break;
        case 124:
        case 2:
            self.keyRight = NO;
            break;
        default:
            break;
    }
}

@end
