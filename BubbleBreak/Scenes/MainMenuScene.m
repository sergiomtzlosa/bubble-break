#import "MainMenuScene.h"
#import "BBCommon.h"
#import "BBTheme.h"
#import "GameSettings.h"
#import "CharacterCatalog.h"
#import "ScoreStore.h"
#import "AudioEngine.h"
#import "GameScene.h"
#import "HelpScene.h"
#import "HighScoreScene.h"
#import "LevelSelectScene.h"

static const CGFloat kRowX = 316.0;
static const CGFloat kRowY = 528.0;
static const CGFloat kRowW = 400.0;
static const CGFloat kRowH = 50.0;
static const CGFloat kRowStep = 58.0;
static const CGFloat kShowcaseX = 760.0;

@interface MainMenuScene ()
@property (nonatomic, strong) NSArray<SKNode *> *menuRows;
@property (nonatomic, strong) NSArray<SKSpriteNode *> *menuPills;
@property (nonatomic, strong) NSArray<SKSpriteNode *> *menuGlows;
@property (nonatomic, strong) NSArray<SKLabelNode *> *menuLabels;
@property (nonatomic, strong) NSArray<SKLabelNode *> *menuValues;
@property (nonatomic, strong) SKTexture *pillSelectedTex;
@property (nonatomic, strong) SKTexture *pillIdleTex;
@property (nonatomic, assign) NSInteger selectedRow;
@property (nonatomic, strong) SKNode *previewHolder;
@property (nonatomic, strong) SKSpriteNode *previewGlow;
@property (nonatomic, strong) SKLabelNode *previewName;
@property (nonatomic, strong) SKLabelNode *previewTagline;
@property (nonatomic, strong) SKLabelNode *bestLabel;
@end

@implementation MainMenuScene

- (void)didMoveToView:(SKView *)view {
    [super didMoveToView:view];
    GameSettings *settings = [GameSettings shared];
    AudioEngine *audio = [AudioEngine shared];
    [audio setMusicVolume:settings.musicVolume];
    [audio setSFXVolume:settings.sfxVolume];
    [audio startMusicForDifficulty:settings.difficulty];

    if (self.menuRows.count > 0) {
        [self refreshMenu];
        [self rebuildPreview];
        return;
    }

    self.backgroundColor = BBHex(0x05081A, 1.0);
    [self buildBackground];
    [self buildTitle];
    [self buildMenu];
    [self buildShowcase];
    [self buildFooter];
    [self refreshMenu];
    [self rebuildPreview];
}

#pragma mark - Background

- (void)buildBackground {
    SKNode *bg = BBMakeSpaceBackground(self.size, YES, 20261217u);
    bg.zPosition = -100;
    [self addChild:bg];
    SKSpriteNode *v = BBVignetteSprite(self.size);
    v.position = CGPointMake(self.size.width / 2.0, self.size.height / 2.0);
    v.zPosition = 2;
    [self addChild:v];
}

#pragma mark - Title

- (void)buildTitle {
    SKSpriteNode *halo = BBGlowSprite(220, BBHex(0x3F8CFF, 0.34));
    halo.position = CGPointMake(512, 668);
    halo.xScale = 2.0;
    halo.yScale = 0.60;
    halo.zPosition = 4;
    [self addChild:halo];

    SKSpriteNode *title = BBGradientTitleSprite(@"BUBBLE BREAK", 76,
        @[BBHex(0xF4FDFF, 1.0), BBHex(0x9BE4FF, 1.0), BBHex(0x4D8DFF, 1.0)], BBHex(0x4FB0FF, 0.85));
    title.position = CGPointMake(512, 664);
    title.zPosition = 10;
    title.name = @"titleLabel";
    [self addChild:title];
    [title runAction:[SKAction repeatActionForever:[SKAction sequence:@[
        [SKAction scaleTo:1.025 duration:1.6],
        [SKAction scaleTo:1.0 duration:1.6],
    ]]]];

    SKLabelNode *subtitle = [SKLabelNode labelNodeWithFontNamed:BB_FONT_DEMI];
    subtitle.verticalAlignmentMode = SKLabelVerticalAlignmentModeCenter;
    subtitle.horizontalAlignmentMode = SKLabelHorizontalAlignmentModeCenter;
    NSFont *subFont = [NSFont fontWithName:BB_FONT_DEMI size:17] ?: [NSFont boldSystemFontOfSize:17];
    subtitle.attributedText = [[NSAttributedString alloc] initWithString:@"POP  ·  SPLIT  ·  BOUNCE" attributes:@{
        NSFontAttributeName: subFont,
        NSForegroundColorAttributeName: BBHex(0xA9C6F5, 0.95),
        NSKernAttributeName: @3.5,
    }];
    subtitle.position = CGPointMake(512, 608);
    subtitle.zPosition = 10;
    subtitle.name = @"subtitleLabel";
    [self addChild:subtitle];
}

#pragma mark - Menu

- (void)buildMenu {
    CGSize pillSize = CGSizeMake(kRowW, kRowH);
    self.pillSelectedTex = BBPillTexture(pillSize, kRowH / 2.0, BBHex(0xFFE98F, 1.0), BBHex(0xF5A623, 1.0), BBHex(0xFFF6D0, 0.95));
    self.pillIdleTex = BBPillTexture(pillSize, kRowH / 2.0, BBHex(0x2A3768, 0.90), BBHex(0x141B3A, 0.92), BBHex(0x6280D8, 0.55));

    NSMutableArray<SKNode *> *rows = [NSMutableArray array];
    NSMutableArray<SKSpriteNode *> *pills = [NSMutableArray array];
    NSMutableArray<SKSpriteNode *> *glows = [NSMutableArray array];
    NSMutableArray<SKLabelNode *> *labels = [NSMutableArray array];
    NSMutableArray<SKLabelNode *> *values = [NSMutableArray array];

    CGFloat y = kRowY;
    for (NSInteger i = 0; i < 6; i++) {
        SKNode *row = [SKNode node];
        row.name = [NSString stringWithFormat:@"menu%ld", (long)i];
        row.position = CGPointMake(kRowX, y);
        row.zPosition = 12;

        SKSpriteNode *glow = BBGlowSprite(112, BBHex(0xFFB43C, 0.46));
        glow.xScale = 1.9;
        glow.yScale = 0.62;
        glow.zPosition = -1;
        glow.alpha = 0.0;
        [row addChild:glow];

        SKSpriteNode *pill = [SKSpriteNode spriteNodeWithTexture:self.pillIdleTex size:pillSize];
        pill.name = [NSString stringWithFormat:@"menuPill%ld", (long)i];
        pill.zPosition = 0; // background layer of the row
        [row addChild:pill];

        // Fixed font: switching fontName on a live SKLabelNode can make SpriteKit
        // drop the glyph texture, so selection only changes color/scale/background.
        // Text sits on its own layer (z 1) above the pill (z 0): equal depths let the
        // opaque pill win the paint order in the live renderer and hide the text.
        SKLabelNode *label = BBMakeLabel(BB_FONT_BOLD, 21, BBHex(0xE6EEFF, 1.0));
        label.horizontalAlignmentMode = SKLabelHorizontalAlignmentModeLeft;
        label.position = CGPointMake(-kRowW / 2.0 + 30, -0.5);
        label.zPosition = 1;
        label.name = [NSString stringWithFormat:@"menuLabel%ld", (long)i];
        [row addChild:label];

        SKLabelNode *value = BBMakeLabel(BB_FONT_DEMI, 19, BBHex(0xE6EEFF, 1.0));
        value.horizontalAlignmentMode = SKLabelHorizontalAlignmentModeRight;
        value.position = CGPointMake(kRowW / 2.0 - 28, -0.5);
        value.zPosition = 1;
        value.name = [NSString stringWithFormat:@"menuValue%ld", (long)i];
        [row addChild:value];

        [self addChild:row];
        [rows addObject:row];
        [pills addObject:pill];
        [glows addObject:glow];
        [labels addObject:label];
        [values addObject:value];
        y -= kRowStep;
    }
    self.menuRows = rows;
    self.menuPills = pills;
    self.menuGlows = glows;
    self.menuLabels = labels;
    self.menuValues = values;
}

- (void)refreshMenu {
    GameSettings *settings = [GameSettings shared];
    BBCharacter *ch = [CharacterCatalog characterAtIndex:settings.characterIndex];
    NSString *charText = [NSString stringWithFormat:@"‹  %@  ›", ch.name];
    NSString *diffText = [NSString stringWithFormat:@"‹  %@  ›", BBDifficultyName(settings.difficulty)];
    NSArray<NSString *> *titles = @[@"PLAY", @"LEVEL SELECT", @"CHARACTER", @"DIFFICULTY", @"HELP", @"HIGH SCORES"];
    NSArray<NSString *> *values = @[@"", @"", charText, diffText, @"", @""];

    for (NSInteger i = 0; i < self.menuPills.count; i++) {
        BOOL selected = (i == self.selectedRow);
        SKSpriteNode *pill = self.menuPills[i];
        SKSpriteNode *glow = self.menuGlows[i];
        SKLabelNode *label = self.menuLabels[i];
        SKLabelNode *value = self.menuValues[i];
        SKNode *row = self.menuRows[i];

        pill.texture = selected ? self.pillSelectedTex : self.pillIdleTex;
        label.text = titles[i];
        label.fontColor = selected ? BBHex(0x2B1A00, 0.95) : BBHex(0xE6EEFF, 1.0);
        value.text = values[i];
        value.fontColor = label.fontColor;

        [row removeActionForKey:@"selectPop"];
        [glow removeAllActions];
        glow.alpha = selected ? 1.0 : 0.0;
        if (selected) {
            [row runAction:[SKAction sequence:@[
                [SKAction scaleTo:1.06 duration:0.07],
                [SKAction scaleTo:1.04 duration:0.08],
            ]] withKey:@"selectPop"];
            [glow runAction:[SKAction repeatActionForever:[SKAction sequence:@[
                [SKAction fadeAlphaTo:0.60 duration:0.9],
                [SKAction fadeAlphaTo:1.0 duration:0.9],
            ]]]];
        } else {
            [row runAction:[SKAction scaleTo:1.0 duration:0.08]];
        }
    }

    NSDictionary *best = [ScoreStore topScores].firstObject;
    self.bestLabel.text = best
        ? [NSString stringWithFormat:@"BEST   %06ld", (long)[best[@"score"] integerValue]]
        : @"BEST   ------";
}

#pragma mark - Showcase

- (void)buildShowcase {
    CGFloat cx = kShowcaseX;
    CGFloat cy = 442.0;

    self.previewGlow = BBGlowSprite(176, BBHex(0xFFFFFF, 0.55));
    self.previewGlow.position = CGPointMake(cx, cy);
    self.previewGlow.xScale = 1.18;
    self.previewGlow.yScale = 1.06;
    self.previewGlow.colorBlendFactor = 1.0;
    self.previewGlow.alpha = 0.60;
    self.previewGlow.zPosition = 4;
    [self addChild:self.previewGlow];
    [self.previewGlow runAction:[SKAction repeatActionForever:[SKAction sequence:@[
        [SKAction fadeAlphaTo:0.42 duration:1.4],
        [SKAction fadeAlphaTo:0.62 duration:1.4],
    ]]]];

    for (NSNumber *r in @[@(122), @(150)]) {
        SKShapeNode *ring = [SKShapeNode shapeNodeWithCircleOfRadius:r.doubleValue];
        ring.fillColor = [NSColor clearColor];
        ring.strokeColor = BBHex(0xA9CCFF, r.doubleValue > 130 ? 0.10 : 0.20);
        ring.lineWidth = r.doubleValue > 130 ? 1.5 : 2.0;
        ring.position = CGPointMake(cx, cy);
        ring.zPosition = 5;
        [self addChild:ring];
    }

    NSArray<NSValue *> *sparklePositions = @[
        [NSValue valueWithPoint:NSMakePoint(cx - 132, cy + 76)],
        [NSValue valueWithPoint:NSMakePoint(cx + 126, cy + 44)],
        [NSValue valueWithPoint:NSMakePoint(cx + 138, cy - 86)],
        [NSValue valueWithPoint:NSMakePoint(cx - 120, cy - 70)],
    ];
    for (NSInteger i = 0; i < sparklePositions.count; i++) {
        CGFloat sz = (i % 2 == 0) ? 28 : 20;
        uint32_t tint = (i % 2 == 0) ? 0xFFE9A8u : 0xD8F0FFu;
        SKSpriteNode *sp = BBSpriteFromBlock(CGSizeMake(sz, sz), ^(CGContextRef ctx, CGSize s) {
            BBDrawSparkle(ctx, CGPointMake(s.width / 2.0, s.height / 2.0), sz * 0.46, BBHex(tint, 0.95));
        });
        sp.position = sparklePositions[i].pointValue;
        sp.zPosition = 9;
        CGFloat d = 0.8 + i * 0.22;
        sp.alpha = 0.45;
        sp.xScale = 0.85;
        sp.yScale = 0.85;
        [sp runAction:[SKAction repeatActionForever:[SKAction sequence:@[
            [SKAction group:@[[SKAction fadeAlphaTo:1.0 duration:d], [SKAction scaleTo:1.15 duration:d]]],
            [SKAction group:@[[SKAction fadeAlphaTo:0.35 duration:d], [SKAction scaleTo:0.80 duration:d]]],
        ]]]];
        [self addChild:sp];
    }

    SKSpriteNode *pedestal = BBSpriteFromBlock(CGSizeMake(280, 80), ^(CGContextRef ctx, CGSize s) {
        CGPoint c = CGPointMake(s.width / 2.0, s.height / 2.0);
        BBDrawGlow(ctx, CGPointMake(c.x, c.y + 2), 98, BBHex(0x5B8CFF, 0.34));
        CGRect e = CGRectMake(c.x - 112, c.y - 17, 224, 38);
        CGPathRef p = CGPathCreateWithEllipseInRect(e, NULL);
        BBFillLinearGradient(ctx, p, @[BBHex(0x8FB6FF, 1.0), BBHex(0x3E56B8, 1.0), BBHex(0x1B2470, 1.0)], NULL,
                             CGPointMake(c.x, c.y + 21), CGPointMake(c.x, c.y - 17));
        CGContextAddPath(ctx, p);
        CGContextSetStrokeColorWithColor(ctx, BBHex(0xCFE2FF, 0.75).CGColor);
        CGContextSetLineWidth(ctx, 2.0);
        CGContextStrokePath(ctx);
        CGPathRelease(p);
        CGRect e2 = CGRectMake(c.x - 86, c.y - 9, 172, 22);
        CGPathRef p2 = CGPathCreateWithEllipseInRect(e2, NULL);
        BBFillLinearGradient(ctx, p2, @[BBHex(0xBCD6FF, 0.95), BBHex(0x5A78E0, 0.9)], NULL,
                             CGPointMake(c.x, c.y + 13), CGPointMake(c.x, c.y - 9));
        CGPathRelease(p2);
    });
    pedestal.position = CGPointMake(cx, 322);
    pedestal.zPosition = 4;
    pedestal.name = @"pedestal";
    [self addChild:pedestal];

    self.previewHolder = [SKNode node];
    self.previewHolder.position = CGPointMake(cx, cy - 4);
    self.previewHolder.zPosition = 6;
    [self addChild:self.previewHolder];

    self.previewName = BBMakeLabel(BB_FONT_HEAVY, 34, BBHex(0xF4F9FF, 1.0));
    self.previewName.position = CGPointMake(cx, 244);
    self.previewName.zPosition = 10;
    self.previewName.name = @"previewName";
    [self addChild:self.previewName];

    self.previewTagline = BBMakeLabel(BB_FONT_DEMI, 17, BBHex(0xFFD66B, 1.0));
    self.previewTagline.position = CGPointMake(cx, 212);
    self.previewTagline.zPosition = 10;
    self.previewTagline.name = @"previewTagline";
    [self addChild:self.previewTagline];

    CGSize bestSize = CGSizeMake(196, 34);
    SKTexture *bestTex = BBPillTexture(bestSize, 17, BBHex(0x26315E, 0.95), BBHex(0x111834, 0.96), BBHex(0xFFD66B, 0.75));
    SKSpriteNode *bestPill = [SKSpriteNode spriteNodeWithTexture:bestTex size:bestSize];
    bestPill.position = CGPointMake(cx, 162);
    bestPill.zPosition = 10;
    [self addChild:bestPill];

    self.bestLabel = BBMakeLabel(BB_FONT_DEMI, 14, BBHex(0xFFE08A, 1.0));
    self.bestLabel.position = CGPointMake(cx, 161);
    self.bestLabel.zPosition = 11;
    self.bestLabel.name = @"bestLabel";
    [self addChild:self.bestLabel];
}

- (void)rebuildPreview {
    [self.previewHolder removeAllChildren];
    [self.previewHolder removeAllActions];
    GameSettings *settings = [GameSettings shared];
    BBCharacter *ch = [CharacterCatalog characterAtIndex:settings.characterIndex];

    [self.previewGlow removeActionForKey:@"glowColor"];
    self.previewGlow.color = BBShade(ch.bodyColor, 0.10);

    SKSpriteNode *character = (SKSpriteNode *)[CharacterCatalog characterNodeAtIndex:settings.characterIndex];
    character.xScale = 2.5;
    character.yScale = 2.5;
    character.position = CGPointZero;
    [self.previewHolder addChild:character];
    [character runAction:[SKAction repeatActionForever:[SKAction sequence:@[
        [SKAction moveByX:0 y:7 duration:1.1],
        [SKAction moveByX:0 y:-7 duration:1.1],
    ]]]];

    self.previewHolder.xScale = 0.82;
    self.previewHolder.yScale = 0.82;
    [self.previewHolder runAction:[SKAction sequence:@[
        [SKAction scaleTo:1.06 duration:0.12],
        [SKAction scaleTo:1.0 duration:0.10],
    ]]];

    self.previewName.text = ch.name;
    self.previewTagline.text = ch.tagline;
    self.previewName.alpha = 0.0;
    self.previewTagline.alpha = 0.0;
    [self.previewName runAction:[SKAction fadeInWithDuration:0.18]];
    [self.previewTagline runAction:[SKAction fadeInWithDuration:0.18]];
}

#pragma mark - Footer

- (void)buildFooter {
    // Control legend along the bottom: visible keycap / mouse icons explain how to
    // move around the game (arrows move / navigate, ENTER or a click selects).
    NSArray<NSDictionary<NSString *, id> *> *hints = @[
        @{@"name": @"footerMove", @"keys": @[@"← →"], @"label": @"MOVE"},
        @{@"name": @"footerNavigate", @"keys": @[@"↑ ↓"], @"label": @"NAVIGATE"},
        @{@"name": @"footerSelect", @"keys": @[@"ENTER"], @"mouse": @YES, @"label": @"SELECT"},
    ];
    BBLayoutControlHints(self, hints, self.size.width / 2.0, 50.0, 13.0, 13.0, 12.0);

    SKLabelNode *features = BBMakeLabel(BB_FONT_MEDIUM, 13, BBHex(0x7F93C4, 1.0));
    features.horizontalAlignmentMode = SKLabelHorizontalAlignmentModeRight;
    features.text = @"6 characters  ·  6 shapes  ·  100 levels";
    features.position = CGPointMake(1000, 50);
    features.zPosition = 12;
    features.name = @"featuresLabel";
    [self addChild:features];

    SKLabelNode *version = BBMakeLabel(BB_FONT_REGULAR, 13, BBHex(0x62739E, 1.0));
    version.horizontalAlignmentMode = SKLabelHorizontalAlignmentModeLeft;
    version.text = @"v1.0";
    version.position = CGPointMake(24, 50);
    version.zPosition = 12;
    version.name = @"versionLabel";
    [self addChild:version];
}

#pragma mark - Actions

- (void)changeCharacterBy:(NSInteger)delta {
    GameSettings *settings = [GameSettings shared];
    NSInteger count = (NSInteger)[CharacterCatalog characters].count;
    NSInteger next = settings.characterIndex + delta;
    next = ((next % count) + count) % count;
    if (next == settings.characterIndex) return;
    settings.characterIndex = next;
    [settings save];
    [self refreshMenu];
    [self rebuildPreview];
    [[AudioEngine shared] playSFX:BBSFXSelect];
}

- (void)changeDifficultyBy:(NSInteger)delta {
    GameSettings *settings = [GameSettings shared];
    NSInteger d = ((NSInteger)settings.difficulty + delta) % 3;
    if (d < 0) d += 3;
    settings.difficulty = (BBDifficulty)d;
    [settings save];
    [self refreshMenu];
    [[AudioEngine shared] playSFX:BBSFXSelect];
}

- (void)activateRow {
    GameSettings *settings = [GameSettings shared];
    SKScene *next = nil;
    switch (self.selectedRow) {
        case 0:
            next = [[GameScene alloc] initWithSize:self.size
                                             level:1
                                        difficulty:settings.difficulty
                                    characterIndex:settings.characterIndex
                                        totalScore:0];
            break;
        case 1:
            next = [[LevelSelectScene alloc] initWithSize:self.size];
            break;
        case 2:
            [self changeCharacterBy:1];
            return;
        case 3:
            [self changeDifficultyBy:1];
            return;
        case 4:
            next = [[HelpScene alloc] initWithSize:self.size];
            break;
        case 5:
            next = [[HighScoreScene alloc] initWithSize:self.size];
            break;
    }
    if (next) {
        next.scaleMode = SKSceneScaleModeResizeFill;
        [[AudioEngine shared] playSFX:BBSFXSelect];
        if ([next isKindOfClass:[GameScene class]]) {
            [[AudioEngine shared] startMusicForDifficulty:settings.difficulty];
        }
        [self.view presentScene:next transition:[SKTransition crossFadeWithDuration:0.35]];
    }
}

- (void)moveSelectionBy:(NSInteger)delta {
    NSInteger count = (NSInteger)self.menuRows.count;
    self.selectedRow = ((self.selectedRow + delta) % count + count) % count;
    [self refreshMenu];
    [[AudioEngine shared] playSFX:BBSFXSelect];
}

#pragma mark - Input

- (void)keyDown:(NSEvent *)event {
    switch (event.keyCode) {
        case 126: // up
            [self moveSelectionBy:-1];
            break;
        case 125: // down
            [self moveSelectionBy:1];
            break;
        case 123: // left
            if (self.selectedRow == 2) [self changeCharacterBy:-1];
            else if (self.selectedRow == 3) [self changeDifficultyBy:-1];
            break;
        case 124: // right
            if (self.selectedRow == 2) [self changeCharacterBy:1];
            else if (self.selectedRow == 3) [self changeDifficultyBy:1];
            break;
        case 36: // return
        case 49: // space
            [self activateRow];
            break;
        default:
            break;
    }
}

#pragma mark - Mouse (menus only — gameplay stays keyboard-driven)

- (NSInteger)rowIndexAtPoint:(CGPoint)point {
    for (NSInteger i = 0; i < (NSInteger)self.menuRows.count; i++) {
        CGPoint c = self.menuRows[i].position;
        if (fabs(point.x - c.x) <= kRowW / 2.0 + 12.0 && fabs(point.y - c.y) <= kRowH / 2.0 + 3.0) {
            return i;
        }
    }
    return NSNotFound;
}

- (void)mouseMoved:(NSEvent *)event {
    CGPoint p = BBScenePointForEvent(self, event);
    NSInteger row = [self rowIndexAtPoint:p];
    if (row == NSNotFound || row == self.selectedRow) return;
    self.selectedRow = row;
    [self refreshMenu];
    [[AudioEngine shared] playSFX:BBSFXSelect];
}

- (void)mouseDown:(NSEvent *)event {
    CGPoint p = BBScenePointForEvent(self, event);
    NSInteger row = [self rowIndexAtPoint:p];
    if (row == NSNotFound) return;
    if (row != self.selectedRow) {
        self.selectedRow = row;
        [self refreshMenu];
    }
    if (row == 2 || row == 3) {
        // Value rows: left half steps back, right half steps forward.
        NSInteger delta = (p.x < self.menuRows[row].position.x) ? -1 : 1;
        if (row == 2) [self changeCharacterBy:delta];
        else [self changeDifficultyBy:delta];
    } else {
        [self activateRow];
    }
}

@end
