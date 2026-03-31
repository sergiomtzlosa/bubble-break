#import "HighScoreScene.h"
#import "BBCommon.h"
#import "BBTheme.h"
#import "BBShapes.h"
#import "ScoreStore.h"
#import "MainMenuScene.h"
#import "AudioEngine.h"

static NSColor *BBDifficultyColor(BBDifficulty d) {
    switch (d) {
        case BBDifficultyEasy: return BBHex(0x4FE3B5, 1.0);
        case BBDifficultyMedium: return BBHex(0x7FA8FF, 1.0);
        default: return BBHex(0xFF7A93, 1.0);
    }
}

@implementation HighScoreScene

- (void)didMoveToView:(SKView *)view {
    [super didMoveToView:view];
    self.backgroundColor = BBHex(0x05081A, 1.0);
    CGSize size = self.size;
    CGFloat w = size.width, h = size.height;

    // ---- backdrop
    SKNode *bg = BBMakeSpaceBackground(size, YES, 0x5C04E5u);
    bg.zPosition = -100;
    [self addChild:bg];
    SKSpriteNode *v = BBVignetteSprite(size);
    v.position = CGPointMake(w / 2.0, h / 2.0);
    v.zPosition = 2;
    [self addChild:v];

    // ---- title
    SKSpriteNode *halo = BBGlowSprite(200, BBHex(0xFFB43C, 0.30));
    halo.position = CGPointMake(w / 2.0, 696);
    halo.xScale = 2.3;
    halo.yScale = 0.52;
    halo.zPosition = 4;
    [self addChild:halo];

    SKSpriteNode *title = BBGradientTitleSprite(@"HIGH SCORES", 48,
        @[BBHex(0xFFFBE6, 1.0), BBHex(0xFFDD75, 1.0), BBHex(0xF29A1E, 1.0)], BBHex(0xFFB43C, 0.80));
    title.position = CGPointMake(w / 2.0, 698);
    title.zPosition = 10;
    title.name = @"titleLabel";
    [self addChild:title];

    // ---- panel
    CGSize panelSize = CGSizeMake(900, 560);
    SKSpriteNode *panel = BBPanelSprite(panelSize, 26);
    panel.position = CGPointMake(w / 2.0, 372);
    panel.zPosition = 8;
    panel.name = @"scorePanel";
    [self addChild:panel];

    // ---- column headers
    NSArray<NSString *> *headers = @[@"RANK", @"SCORE", @"LEVEL", @"DIFFICULTY", @"CHARACTER"];
    CGFloat headerX[] = {126, 300, 462, 640, 830};
    for (NSInteger i = 0; i < headers.count; i++) {
        SKLabelNode *label = [SKLabelNode labelNodeWithFontNamed:BB_FONT_DEMI];
        label.verticalAlignmentMode = SKLabelVerticalAlignmentModeCenter;
        NSFont *font = [NSFont fontWithName:BB_FONT_DEMI size:12.5] ?: [NSFont boldSystemFontOfSize:12.5];
        label.attributedText = [[NSAttributedString alloc] initWithString:headers[i] attributes:@{
            NSFontAttributeName: font,
            NSForegroundColorAttributeName: BBHex(0x8FA7D8, 1.0),
            NSKernAttributeName: @1.8,
        }];
        label.position = CGPointMake(headerX[i], 614);
        label.zPosition = 12;
        [self addChild:label];
    }

    // gradient divider under the headers
    SKSpriteNode *divider = BBSpriteFromBlock(CGSizeMake(812, 3), ^(CGContextRef ctx, CGSize s) {
        CGPathRef p = CGPathCreateWithRect(CGRectMake(0, 0, s.width, s.height), NULL);
        BBFillLinearGradient(ctx, p, @[
            BBHex(0x8FB8FF, 0.0), BBHex(0x8FB8FF, 0.55), BBHex(0xFFD66B, 0.60),
            BBHex(0x8FB8FF, 0.55), BBHex(0x8FB8FF, 0.0),
        ], NULL, CGPointMake(0, 0), CGPointMake(s.width, 0));
        CGPathRelease(p);
    });
    divider.position = CGPointMake(w / 2.0, 594);
    divider.zPosition = 12;
    [self addChild:divider];

    NSArray<NSDictionary *> *scores = [ScoreStore topScores];
    if (scores.count == 0) {
        [self buildEmptyState];
    } else {
        [self buildRows:scores];
    }

    // ---- footer prompt pill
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

#pragma mark - Rows

- (void)buildRows:(NSArray<NSDictionary *> *)scores {
    CGFloat cx = self.size.width / 2.0;

    SKTexture *evenTex = BBPillTexture(CGSizeMake(812, 38), 12,
                                       BBHex(0x2C3D78, 0.62), BBHex(0x18224A, 0.55), BBHex(0x7C9CEA, 0.26));
    SKTexture *oddTex = BBPillTexture(CGSizeMake(812, 38), 12,
                                      BBHex(0x1E2A58, 0.42), BBHex(0x111A3A, 0.38), BBHex(0x5F7ED8, 0.14));

    NSArray<NSColor *> *topColors = @[BBHex(0xFFE9A8, 1.0), BBHex(0xDCE5F5, 1.0), BBHex(0xF0C39A, 1.0)];
    CGFloat colX[] = {126, 300, 462, 640, 830};

    CGFloat rowY = 566;
    for (NSInteger i = 0; i < (NSInteger)scores.count && i < 10; i++) {
        NSDictionary *entry = scores[i];
        NSColor *rowColor = (i < 3) ? topColors[i] : BBHex(0xD5E1F8, 1.0);

        SKSpriteNode *row = [SKSpriteNode spriteNodeWithTexture:(i % 2 == 0 ? evenTex : oddTex)
                                                           size:CGSizeMake(812, 38)];
        row.position = CGPointMake(cx, rowY);
        row.zPosition = 11;
        row.name = [NSString stringWithFormat:@"scoreRow%ld", (long)i];
        [self addChild:row];

        if (i < 3) {
            SKSpriteNode *medal = [self medalForRank:i center:CGPointMake(colX[0], rowY) parentZ:14];
            medal.name = [NSString stringWithFormat:@"medal%ld", (long)i];
            (void)medal;
        } else {
            SKLabelNode *rank = BBMakeLabel(BB_FONT_DEMI, 16.5, BBHex(0x9DB2DE, 1.0));
            rank.text = [NSString stringWithFormat:@"#%ld", (long)(i + 1)];
            rank.position = CGPointMake(colX[0], rowY);
            rank.zPosition = 13;
            [self addChild:rank];
        }

        NSInteger score = [entry[@"score"] integerValue];
        NSInteger level = [entry[@"level"] integerValue];
        BBDifficulty diff = (BBDifficulty)[entry[@"difficulty"] integerValue];
        NSString *character = entry[@"character"] ?: @"?";

        SKLabelNode *scoreLabel = BBMakeLabel(BB_FONT_HEAVY, 19, rowColor);
        scoreLabel.text = [NSString stringWithFormat:@"%06ld", (long)score];
        scoreLabel.position = CGPointMake(colX[1], rowY);
        scoreLabel.zPosition = 13;
        scoreLabel.name = [NSString stringWithFormat:@"scoreValue%ld", (long)i];
        [self addChild:scoreLabel];

        SKLabelNode *levelLabel = BBMakeLabel(BB_FONT_DEMI, 16.5, rowColor);
        levelLabel.text = [NSString stringWithFormat:@"%03ld", (long)level];
        levelLabel.position = CGPointMake(colX[2], rowY);
        levelLabel.zPosition = 13;
        [self addChild:levelLabel];

        SKLabelNode *diffLabel = BBMakeLabel(BB_FONT_BOLD, 13.5, BBDifficultyColor(diff));
        diffLabel.text = BBDifficultyName(diff);
        diffLabel.position = CGPointMake(colX[3], rowY);
        diffLabel.zPosition = 13;
        diffLabel.name = [NSString stringWithFormat:@"scoreDifficulty%ld", (long)i];
        [self addChild:diffLabel];

        SKLabelNode *charLabel = BBMakeLabel(BB_FONT_DEMI, 16.5, rowColor);
        charLabel.text = character;
        charLabel.position = CGPointMake(colX[4], rowY);
        charLabel.zPosition = 13;
        [self addChild:charLabel];

        rowY -= 46;
    }
}

- (SKSpriteNode *)medalForRank:(NSInteger)rank center:(CGPoint)center parentZ:(CGFloat)z {
    NSArray<NSArray<NSNumber *> *> *palettes = @[
        @[@0xFFF3B0, @0xFFD24A, @0xE08A0E, @0x8A4E00, @0x3A2200], // gold
        @[@0xFFFFFF, @0xC9D4E8, @0x8492AE, @0x4E5A76, @0x1C2538], // silver
        @[@0xFFD9B0, @0xE39A5C, @0xB0642A, @0x6E3A12, @0x2E1604], // bronze
    ];
    NSArray<NSNumber *> *pal = palettes[MIN(rank, 2)];
    uint32_t cLight = [pal[0] unsignedIntValue];
    uint32_t cMid = [pal[1] unsignedIntValue];
    uint32_t cDeep = [pal[2] unsignedIntValue];
    uint32_t cEdge = [pal[3] unsignedIntValue];

    CGFloat side = 40;
    SKSpriteNode *medal = BBSpriteFromBlock(CGSizeMake(side, side), ^(CGContextRef ctx, CGSize s) {
        CGPoint c = CGPointMake(s.width / 2.0, s.height / 2.0);
        BBDrawGlow(ctx, c, 19.5, BBHex(cMid, 0.42));
        CGPathRef circ = CGPathCreateWithEllipseInRect(CGRectMake(c.x - 15.5, c.y - 15.5, 31, 31), NULL);
        BBFillLinearGradient(ctx, circ, @[BBHex(cLight, 1.0), BBHex(cMid, 1.0), BBHex(cDeep, 1.0)], NULL,
                             CGPointMake(c.x - 6, c.y + 15.5), CGPointMake(c.x + 6, c.y - 15.5));
        CGContextSaveGState(ctx);
        CGContextAddPath(ctx, circ);
        CGContextClip(ctx);
        // bevel ring
        CGContextAddPath(ctx, circ);
        CGContextSetStrokeColorWithColor(ctx, BBHex(cEdge, 0.85).CGColor);
        CGContextSetLineWidth(ctx, 3.2);
        CGContextStrokePath(ctx);
        // glossy highlight
        CGContextSetFillColorWithColor(ctx, BBHex(0xFFFFFF, 0.50).CGColor);
        CGContextFillEllipseInRect(ctx, CGRectMake(c.x - 9.5, c.y + 3.2, 15.0, 6.5));
        CGContextRestoreGState(ctx);
        CGContextAddPath(ctx, circ);
        CGContextSetStrokeColorWithColor(ctx, BBHex(cEdge, 0.95).CGColor);
        CGContextSetLineWidth(ctx, 1.8);
        CGContextStrokePath(ctx);
        CGPathRelease(circ);
    });
    medal.position = center;
    medal.zPosition = z;
    [self addChild:medal];

    SKLabelNode *num = BBMakeLabel(BB_FONT_HEAVY, 16, BBHex(cEdge, 1.0));
    num.text = [NSString stringWithFormat:@"%ld", (long)(rank + 1)];
    num.position = CGPointMake(center.x, center.y - 0.8);
    num.zPosition = z + 1;
    [self addChild:num];
    return medal;
}

#pragma mark - Empty state

- (void)buildEmptyState {
    CGFloat cy = 468;
    NSArray<NSDictionary *> *bubbles = @[
        @{@"x": @436, @"y": @(cy - 6), @"r": @25.0, @"shape": @(BBShapeCircle), @"color": @0xFF6FA5u, @"seed": @41u},
        @{@"x": @512, @"y": @(cy + 14), @"r": @36.0, @"shape": @(BBShapeCircle), @"color": @0x9B7BFFu, @"seed": @42u},
        @{@"x": @590, @"y": @(cy - 10), @"r": @22.0, @"shape": @(BBShapeStar), @"color": @0xFFC94Au, @"seed": @43u},
    ];
    for (NSInteger i = 0; i < (NSInteger)bubbles.count; i++) {
        NSDictionary *b = bubbles[i];
        SKSpriteNode *art = [self bubbleArtAt:CGPointMake([b[@"x"] doubleValue], [b[@"y"] doubleValue])
                                       radius:[b[@"r"] doubleValue]
                                        shape:[b[@"shape"] integerValue]
                                       seed:[b[@"seed"] unsignedIntValue]
                                      color:BBHex([b[@"color"] unsignedIntValue], 1.0)];
        art.zPosition = 12;
        [self addChild:art];
        CGFloat bob = (i == 1) ? 7.0 : 4.5;
        CGFloat dur = 1.3 + i * 0.25;
        [art runAction:[SKAction repeatActionForever:[SKAction sequence:@[
            [SKAction moveByX:0 y:bob duration:dur],
            [SKAction moveByX:0 y:-bob duration:dur],
        ]]]];
    }

    // little sparkles around the trio
    for (NSInteger i = 0; i < 4; i++) {
        CGFloat sz = (i % 2 == 0) ? 12 : 8;
        SKSpriteNode *sp = BBSpriteFromBlock(CGSizeMake(sz * 2, sz * 2), ^(CGContextRef ctx, CGSize s) {
            BBDrawSparkle(ctx, CGPointMake(s.width / 2.0, s.height / 2.0), sz, BBHex(0xFFF6D0, 0.92));
        });
        CGPoint pts[] = {{392, 492}, {486, 524}, {638, 486}, {566, 512}};
        sp.position = pts[i];
        sp.zPosition = 13;
        [self addChild:sp];
        CGFloat d = 0.7 + i * 0.17;
        [sp runAction:[SKAction repeatActionForever:[SKAction sequence:@[
            [SKAction fadeAlphaTo:0.30 duration:d],
            [SKAction fadeAlphaTo:1.0 duration:d],
        ]]]];
    }

    SKLabelNode *empty = BBMakeLabel(BB_FONT_DEMI, 20, BBHex(0xC9D8F2, 1.0));
    empty.text = @"No scores yet. Go pop some bubbles!";
    empty.position = CGPointMake(self.size.width / 2.0, 384);
    empty.zPosition = 12;
    empty.name = @"emptyLabel";
    [self addChild:empty];

    SKLabelNode *sub = BBMakeLabel(BB_FONT_MEDIUM, 15, BBHex(0x8FA7D8, 1.0));
    sub.text = @"Finish a run to claim your place on the board.";
    sub.position = CGPointMake(self.size.width / 2.0, 350);
    sub.zPosition = 12;
    [self addChild:sub];
}

- (SKSpriteNode *)bubbleArtAt:(CGPoint)pos radius:(CGFloat)r shape:(NSInteger)shape seed:(uint32_t)seed color:(NSColor *)color {
    CGFloat side = ceil(r * 2.0 + 40.0);
    CGSize logical = CGSizeMake(side, side);
    SKSpriteNode *sprite = BBSpriteFromBlock(logical, ^(CGContextRef ctx, CGSize s) {
        CGContextTranslateCTM(ctx, s.width / 2.0, s.height / 2.0);
        BBDrawGlow(ctx, CGPointZero, r * 1.7, BBAlpha(color, 0.40));
        CGPathRef p = BBCreateShapePath(shape, r, seed);
        BBFillLinearGradient(ctx, p, @[BBShade(color, 0.46), color, BBShade(color, -0.32)], NULL,
                             CGPointMake(-r * 0.35, r * 0.5), CGPointMake(r * 0.3, -r * 0.55));
        CGContextSaveGState(ctx);
        CGContextAddPath(ctx, p);
        CGContextClip(ctx);
        BBFillRadialGradient(ctx, CGPointMake(-r * 0.30, r * 0.36), r * 0.85,
                             @[BBHex(0xFFFFFF, 0.34), BBHex(0xFFFFFF, 0.0)], NULL);
        CGContextSetStrokeColorWithColor(ctx, BBHex(0xFFFFFF, 0.30).CGColor);
        CGContextSetLineWidth(ctx, r * 0.16);
        CGContextAddPath(ctx, p);
        CGContextStrokePath(ctx);
        CGContextSaveGState(ctx);
        CGContextTranslateCTM(ctx, -r * 0.30, r * 0.38);
        CGContextRotateCTM(ctx, -0.56);
        CGContextSetFillColorWithColor(ctx, BBHex(0xFFFFFF, 0.64).CGColor);
        CGContextFillEllipseInRect(ctx, CGRectMake(-r * 0.26, -r * 0.09, r * 0.52, r * 0.18));
        CGContextRestoreGState(ctx);
        CGContextSetFillColorWithColor(ctx, BBHex(0xFFFFFF, 0.84).CGColor);
        CGFloat dr = r * 0.075;
        CGContextFillEllipseInRect(ctx, CGRectMake(r * 0.14 - dr, r * 0.55 - dr, dr * 2.0, dr * 2.0));
        CGContextRestoreGState(ctx);
        CGContextAddPath(ctx, p);
        CGContextSetStrokeColorWithColor(ctx, BBShade(color, -0.60).CGColor);
        CGContextSetLineWidth(ctx, MAX(2.0, r * 0.065));
        CGContextSetLineJoin(ctx, kCGLineJoinRound);
        CGContextStrokePath(ctx);
        CGPathRelease(p);
    });
    sprite.position = pos;
    return sprite;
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
