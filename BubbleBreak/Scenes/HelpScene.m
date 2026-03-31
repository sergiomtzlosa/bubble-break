#import "HelpScene.h"
#import "BBCommon.h"
#import "BBTheme.h"
#import "BBShapes.h"
#import "MainMenuScene.h"
#import "AudioEngine.h"

@implementation HelpScene

- (void)didMoveToView:(SKView *)view {
    [super didMoveToView:view];
    self.backgroundColor = BBHex(0x05081A, 1.0);
    CGSize size = self.size;
    CGFloat w = size.width, h = size.height;

    SKNode *bg = BBMakeSpaceBackground(size, YES, 0xC0FFEEu);
    bg.zPosition = -100;
    [self addChild:bg];
    SKSpriteNode *v = BBVignetteSprite(size);
    v.position = CGPointMake(w / 2.0, h / 2.0);
    v.zPosition = 2;
    [self addChild:v];

    // panel
    CGSize panelSize = CGSizeMake(900, 540);
    SKSpriteNode *panel = BBPanelSprite(panelSize, 26);
    panel.position = CGPointMake(w / 2.0, 385);
    panel.zPosition = 10;
    panel.name = @"helpPanel";
    [self addChild:panel];

    // title
    SKSpriteNode *title = BBGradientTitleSprite(@"HOW TO PLAY", 46,
        @[BBHex(0xF4FDFF, 1.0), BBHex(0x9BE4FF, 1.0), BBHex(0x4D8DFF, 1.0)], BBHex(0x4FB0FF, 0.85));
    title.position = CGPointMake(w / 2.0, 694);
    title.zPosition = 12;
    title.name = @"titleLabel";
    [self addChild:title];

    // ---- left column: controls, objective, danger
    [self sectionHeader:@"CONTROLS" x:92 y:612];
    [self keycapRow:@[@"← →", @"A D"] text:@"Move your shooter" x:92 y:568];
    [self keycapRow:@[@"SPACE"] text:@"Fire the bubble wire upward" x:92 y:532];
    [self keycapRow:@[@"P / ESC"] text:@"Pause the game while playing" x:92 y:496];
    [self keycapRow:@[@"ENTER"] text:@"Confirm / continue" x:92 y:460];
    [self keycapRow:@[@"ESC"] text:@"Go back in menus (resumes in pause)" x:92 y:424];
    [self keycapRow:@[@"CLICK"] text:@"Point + click in menus (not in play)" x:92 y:388];

    [self sectionHeader:@"OBJECTIVE" x:92 y:338];
    [self bodyLine:@"Pop every bubble before the timer runs out." x:92 y:306 size:16];
    [self bodyLine:@"Clear all 100 levels to become a legend." x:92 y:280 size:16];

    [self sectionHeader:@"DANGER" x:92 y:236];
    [self bodyLine:@"A bubble touching you costs a life — you have 3." x:92 y:204 size:16];
    [self bodyLine:@"Bubbles bounce off the walls, floor and ceiling." x:92 y:178 size:16];

    // ---- right column: bubble evolution + scoring
    [self sectionHeader:@"BUBBLE EVOLUTION" x:540 y:612];

    NSColor *pink = BBHex(0xFF6FA5, 1.0);
    NSColor *violet = BBHex(0x9B7BFF, 1.0);
    NSColor *gold = BBHex(0xFFC94A, 1.0);

    // row 1: large -> 2 medium
    [self addChild:[self bubbleArtAt:CGPointMake(574, 564) radius:21 shape:BBShapeHeart seed:11 color:pink]];
    [self addChild:[self bubbleArtAt:CGPointMake(624, 572) radius:13 shape:BBShapeCircle seed:12 color:violet]];
    [self addChild:[self bubbleArtAt:CGPointMake(624, 556) radius:13 shape:BBShapeCircle seed:13 color:violet]];
    [self evolutionText:@"Large  →  2 medium" y:564];
    [self pointsText:@"+10 pts" y:564];

    // row 2: medium -> 2 small
    [self addChild:[self bubbleArtAt:CGPointMake(574, 518) radius:15 shape:BBShapeCircle seed:14 color:violet]];
    [self addChild:[self bubbleArtAt:CGPointMake(616, 525) radius:9.5 shape:BBShapeStar seed:15 color:gold]];
    [self addChild:[self bubbleArtAt:CGPointMake(616, 511) radius:9.5 shape:BBShapeStar seed:16 color:gold]];
    [self evolutionText:@"Medium  →  2 small" y:518];
    [self pointsText:@"+20 pts" y:518];

    // row 3: small -> pop
    [self addChild:[self bubbleArtAt:CGPointMake(574, 472) radius:11 shape:BBShapeStar seed:17 color:gold]];
    [self addChild:[self sparkleAt:CGPointMake(601, 479) size:9]];
    [self addChild:[self sparkleAt:CGPointMake(606, 467) size:5.5]];
    [self evolutionText:@"Small  →  POP!" y:472];
    [self pointsText:@"+50 pts" y:472];

    [self bodyLine:@"Points are multiplied ×1 / ×2 / ×3 on Easy / Medium / Hard." x:540 y:432 size:13.5 dim:YES];

    [self sectionHeader:@"LEVELS" x:540 y:392];
    [self bodyLine:@"100 deterministic levels. Every level is unlocked —" x:540 y:360 size:16];
    [self bodyLine:@"jump straight to any of them from Level Select." x:540 y:336 size:16];
    [self bodyLine:@"6 characters and 3 difficulties are picked in the menu." x:540 y:312 size:16];

    [self sectionHeader:@"SCORING" x:540 y:272];
    [self bodyLine:@"Level clear bonus = time left × 5 × difficulty." x:540 y:240 size:16];
    [self bodyLine:@"You have 3 lives — lose them all and the run ends." x:540 y:216 size:16];

    // footer prompt pill
    NSString *prompt = @"Click or press ENTER / ESC to return";
    CGFloat promptFont = 14.5;
    CGSize textSize = BBMeasureText(prompt, BB_FONT_BOLD, promptFont);
    CGSize pillSize = CGSizeMake(ceil(textSize.width) + 64, 38);
    SKTexture *pillTex = BBPillTexture(pillSize, pillSize.height / 2.0,
                                       BBHex(0x5A4516, 0.96), BBHex(0x2A1E08, 0.97), BBHex(0xFFD66B, 0.9));
    SKSpriteNode *pill = [SKSpriteNode spriteNodeWithTexture:pillTex size:pillSize];
    pill.position = CGPointMake(w / 2.0, 54);
    pill.zPosition = 12;
    pill.name = @"promptPill";
    [self addChild:pill];

    SKLabelNode *promptLabel = BBMakeLabel(BB_FONT_BOLD, promptFont, BBHex(0xFFE9A8, 1.0));
    promptLabel.text = prompt;
    promptLabel.position = CGPointMake(w / 2.0, 53.5);
    promptLabel.zPosition = 13;
    promptLabel.name = @"promptLabel";
    [self addChild:promptLabel];
}

#pragma mark - Building blocks

- (SKLabelNode *)sectionHeader:(NSString *)text x:(CGFloat)x y:(CGFloat)y {
    SKLabelNode *l = [SKLabelNode labelNodeWithFontNamed:BB_FONT_BOLD];
    l.verticalAlignmentMode = SKLabelVerticalAlignmentModeCenter;
    l.horizontalAlignmentMode = SKLabelHorizontalAlignmentModeLeft;
    NSFont *font = [NSFont fontWithName:BB_FONT_BOLD size:14] ?: [NSFont boldSystemFontOfSize:14];
    l.attributedText = [[NSAttributedString alloc] initWithString:text attributes:@{
        NSFontAttributeName: font,
        NSForegroundColorAttributeName: BBHex(0xFFD66B, 1.0),
        NSKernAttributeName: @2.2,
    }];
    l.position = CGPointMake(x, y);
    l.zPosition = 12;
    l.name = [NSString stringWithFormat:@"header_%@", text];
    [self addChild:l];
    return l;
}

- (void)bodyLine:(NSString *)text x:(CGFloat)x y:(CGFloat)y size:(CGFloat)size dim:(BOOL)dim {
    SKLabelNode *l = BBMakeLabel(BB_FONT_MEDIUM, size, BBHex(dim ? 0x8FA7D8 : 0xD5E1F8, 1.0));
    l.horizontalAlignmentMode = SKLabelHorizontalAlignmentModeLeft;
    l.text = text;
    l.position = CGPointMake(x, y);
    l.zPosition = 12;
    [self addChild:l];
}

- (void)bodyLine:(NSString *)text x:(CGFloat)x y:(CGFloat)y size:(CGFloat)size {
    [self bodyLine:text x:x y:y size:size dim:NO];
}

- (void)keycapRow:(NSArray<NSString *> *)keys text:(NSString *)text x:(CGFloat)x y:(CGFloat)y {
    const CGFloat keyFont = 12.5;
    CGFloat cursor = x;
    for (NSString *k in keys) {
        CGSize ts = BBMeasureText(k, BB_FONT_DEMI, keyFont);
        CGFloat kw = ceil(ts.width + keyFont * 1.5);
        SKNode *key = BBKeycapNode(k, keyFont);
        key.position = CGPointMake(cursor + kw / 2.0, y);
        key.zPosition = 12;
        [self addChild:key];
        cursor += kw + 7;
    }
    SKLabelNode *label = BBMakeLabel(BB_FONT_MEDIUM, 16, BBHex(0xD5E1F8, 1.0));
    label.horizontalAlignmentMode = SKLabelHorizontalAlignmentModeLeft;
    label.text = text;
    label.position = CGPointMake(cursor + 9, y);
    label.zPosition = 12;
    label.name = [NSString stringWithFormat:@"helpRow_%@", keys.firstObject];
    [self addChild:label];
}

- (void)evolutionText:(NSString *)text y:(CGFloat)y {
    SKLabelNode *label = BBMakeLabel(BB_FONT_MEDIUM, 16.5, BBHex(0xE2ECFF, 1.0));
    label.horizontalAlignmentMode = SKLabelHorizontalAlignmentModeLeft;
    label.text = text;
    label.position = CGPointMake(660, y);
    label.zPosition = 12;
    [self addChild:label];
}

- (void)pointsText:(NSString *)text y:(CGFloat)y {
    SKLabelNode *label = BBMakeLabel(BB_FONT_DEMI, 14.5, BBHex(0xFFD66B, 1.0));
    label.horizontalAlignmentMode = SKLabelHorizontalAlignmentModeRight;
    label.text = text;
    label.position = CGPointMake(908, y);
    label.zPosition = 12;
    [self addChild:label];
}

- (SKSpriteNode *)bubbleArtAt:(CGPoint)pos radius:(CGFloat)r shape:(NSInteger)shape seed:(uint32_t)seed color:(NSColor *)color {
    CGFloat side = ceil(r * 2.0 + 24.0);
    CGSize logical = CGSizeMake(side, side);
    SKSpriteNode *sprite = BBSpriteFromBlock(logical, ^(CGContextRef ctx, CGSize s) {
        CGContextTranslateCTM(ctx, s.width / 2.0, s.height / 2.0);
        BBDrawGlow(ctx, CGPointZero, r * 1.55, BBAlpha(color, 0.38));
        CGPathRef p = BBCreateShapePath(shape, r, seed);
        BBFillLinearGradient(ctx, p, @[BBShade(color, 0.46), color, BBShade(color, -0.30)], NULL,
                             CGPointMake(-r * 0.35, r * 0.5), CGPointMake(r * 0.3, -r * 0.55));
        CGContextSaveGState(ctx);
        CGContextAddPath(ctx, p);
        CGContextClip(ctx);
        CGContextSaveGState(ctx);
        CGContextTranslateCTM(ctx, -r * 0.30, r * 0.38);
        CGContextRotateCTM(ctx, -0.56);
        CGContextSetFillColorWithColor(ctx, BBHex(0xFFFFFF, 0.60).CGColor);
        CGContextFillEllipseInRect(ctx, CGRectMake(-r * 0.26, -r * 0.09, r * 0.52, r * 0.18));
        CGContextRestoreGState(ctx);
        CGContextRestoreGState(ctx);
        CGContextAddPath(ctx, p);
        CGContextSetStrokeColorWithColor(ctx, BBShade(color, -0.58).CGColor);
        CGContextSetLineWidth(ctx, MAX(1.6, r * 0.075));
        CGContextSetLineJoin(ctx, kCGLineJoinRound);
        CGContextStrokePath(ctx);
        CGPathRelease(p);
    });
    sprite.position = pos;
    sprite.zPosition = 12;
    return sprite;
}

- (SKSpriteNode *)sparkleAt:(CGPoint)pos size:(CGFloat)size {
    SKSpriteNode *sp = BBSpriteFromBlock(CGSizeMake(size * 2.0, size * 2.0), ^(CGContextRef ctx, CGSize s) {
        BBDrawSparkle(ctx, CGPointMake(s.width / 2.0, s.height / 2.0), size * 0.9, BBHex(0xFFF6D0, 0.95));
    });
    sp.position = pos;
    sp.zPosition = 12;
    return sp;
}

#pragma mark - Input

- (void)returnToMenu {
    [[AudioEngine shared] playSFX:BBSFXBack];
    MainMenuScene *next = [[MainMenuScene alloc] initWithSize:self.size];
    next.scaleMode = SKSceneScaleModeResizeFill;
    [self.view presentScene:next transition:[SKTransition crossFadeWithDuration:0.3]];
}

- (void)keyDown:(NSEvent *)event {
    if (event.keyCode == 36 || event.keyCode == 53 || event.keyCode == 49) {
        [self returnToMenu];
    }
}

- (void)mouseDown:(NSEvent *)event {
    [self returnToMenu];
}

@end
