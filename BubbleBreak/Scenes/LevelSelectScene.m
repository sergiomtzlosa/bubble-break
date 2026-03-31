#import "LevelSelectScene.h"
#import "BBCommon.h"
#import "BBTheme.h"
#import "GameSettings.h"
#import "GameScene.h"
#import "MainMenuScene.h"
#import "AudioEngine.h"

static const CGFloat kCellSize = 50.0;
static const CGFloat kCellPitch = 56.0;

static NSColor *BBLevelDifficultyTint(BBDifficulty d) {
    switch (d) {
        case BBDifficultyEasy: return BBHex(0x2ED3A6, 1.0);
        case BBDifficultyMedium: return BBHex(0x5B8CFF, 1.0);
        default: return BBHex(0xFF5A7A, 1.0);
    }
}

@interface LevelSelectScene ()
@property (nonatomic, assign) NSInteger selected;
@property (nonatomic, strong) NSMutableArray<SKSpriteNode *> *cells;
@property (nonatomic, strong) NSMutableArray<SKLabelNode *> *cellLabels;
@property (nonatomic, strong) SKTexture *cellNormalTex;
@property (nonatomic, strong) SKTexture *cellSelectedTex;
@property (nonatomic, strong) SKSpriteNode *selectedGlow;
@property (nonatomic, strong) SKLabelNode *subtitleLabel;
@end

@implementation LevelSelectScene

- (void)didMoveToView:(SKView *)view {
    [super didMoveToView:view];
    if (self.cells.count > 0) return;

    self.backgroundColor = BBHex(0x05081A, 1.0);
    self.cells = [NSMutableArray array];
    self.cellLabels = [NSMutableArray array];
    self.selected = 0;
    CGSize size = self.size;
    CGFloat w = size.width, h = size.height;

    // ---- backdrop
    SKNode *bg = BBMakeSpaceBackground(size, YES, 0x1E7E1u);
    bg.zPosition = -100;
    [self addChild:bg];
    SKSpriteNode *v = BBVignetteSprite(size);
    v.position = CGPointMake(w / 2.0, h / 2.0);
    v.zPosition = 2;
    [self addChild:v];

    // ---- title
    SKSpriteNode *halo = BBGlowSprite(190, BBHex(0x3F8CFF, 0.30));
    halo.position = CGPointMake(w / 2.0, 698);
    halo.xScale = 2.0;
    halo.yScale = 0.50;
    halo.zPosition = 4;
    [self addChild:halo];

    SKSpriteNode *title = BBGradientTitleSprite(@"SELECT A LEVEL", 44,
        @[BBHex(0xF4FDFF, 1.0), BBHex(0x9BE4FF, 1.0), BBHex(0x4D8DFF, 1.0)], BBHex(0x4FB0FF, 0.85));
    title.position = CGPointMake(w / 2.0, 700);
    title.zPosition = 10;
    title.name = @"titleLabel";
    [self addChild:title];

    // ---- difficulty subtitle
    GameSettings *settings = [GameSettings shared];
    SKLabelNode *subtitle = [SKLabelNode labelNodeWithFontNamed:BB_FONT_DEMI];
    subtitle.verticalAlignmentMode = SKLabelVerticalAlignmentModeCenter;
    subtitle.horizontalAlignmentMode = SKLabelHorizontalAlignmentModeCenter;
    [self setSubtitle:subtitle difficulty:settings.difficulty];
    subtitle.position = CGPointMake(w / 2.0, 652);
    subtitle.zPosition = 10;
    subtitle.name = @"subtitleLabel";
    [self addChild:subtitle];
    self.subtitleLabel = subtitle;

    // ---- shared cell textures
    CGSize cellSize = CGSizeMake(kCellSize, kCellSize);
    self.cellNormalTex = BBPillTexture(cellSize, 14.0,
                                       BBHex(0x2B3A72, 0.92), BBHex(0x151D42, 0.94), BBHex(0x5F7ED8, 0.55));
    self.cellSelectedTex = BBPillTexture(cellSize, 14.0,
                                         BBHex(0xFFE98F, 1.0), BBHex(0xF5A623, 1.0), BBHex(0xFFF6D0, 0.95));

    // ---- selection glow (single shared sprite placed behind the active cell)
    self.selectedGlow = BBGlowSprite(56, BBHex(0xFFB43C, 0.55));
    self.selectedGlow.zPosition = 11;
    self.selectedGlow.name = @"selectedGlow";
    [self addChild:self.selectedGlow];
    [self.selectedGlow runAction:[SKAction repeatActionForever:[SKAction sequence:@[
        [SKAction group:@[[SKAction fadeAlphaTo:0.60 duration:0.8], [SKAction scaleTo:0.92 duration:0.8]]],
        [SKAction group:@[[SKAction fadeAlphaTo:1.0 duration:0.8], [SKAction scaleTo:1.06 duration:0.8]]],
    ]]]];

    // ---- 10x10 grid
    CGFloat startX = (w - (9 * kCellPitch)) / 2.0;   // 260
    CGFloat startY = 606.0;
    for (NSInteger i = 0; i < 100; i++) {
        NSInteger row = i / 10;
        NSInteger col = i % 10;
        CGPoint center = CGPointMake(startX + col * kCellPitch, startY - row * kCellPitch);

        SKSpriteNode *cell = [SKSpriteNode spriteNodeWithTexture:self.cellNormalTex size:cellSize];
        cell.position = center;
        cell.zPosition = 12;
        cell.name = [NSString stringWithFormat:@"levelCell%ld", (long)i];
        [self addChild:cell];
        [self.cells addObject:cell];

        // Fixed font: switching fontName on a live SKLabelNode can make SpriteKit
        // drop the glyph texture, so selection only changes color/scale/background.
        SKLabelNode *label = BBMakeLabel(BB_FONT_BOLD, 17, BBHex(0xDCE7FF, 1.0));
        label.text = [NSString stringWithFormat:@"%ld", (long)(i + 1)];
        label.position = CGPointMake(center.x, center.y - 0.5);
        label.zPosition = 13;
        label.name = [NSString stringWithFormat:@"levelLabel%ld", (long)i];
        [self addChild:label];
        [self.cellLabels addObject:label];
    }

    // ---- footer: keycap hints centered
    [self buildFooter];

    [self refreshSelection];
}

- (void)setSubtitle:(SKLabelNode *)subtitle difficulty:(BBDifficulty)diff {
    NSFont *font = [NSFont fontWithName:BB_FONT_DEMI size:15] ?: [NSFont boldSystemFontOfSize:15];
    NSString *text = [NSString stringWithFormat:@"DIFFICULTY  ·  %@", BBDifficultyName(diff)];
    subtitle.attributedText = [[NSAttributedString alloc] initWithString:text attributes:@{
        NSFontAttributeName: font,
        NSForegroundColorAttributeName: BBLevelDifficultyTint(diff),
        NSKernAttributeName: @2.0,
    }];
}

- (void)buildFooter {
    NSArray<NSDictionary<NSString *, id> *> *hints = @[
        @{@"name": @"footerSelect", @"keys": @[@"← ↑ ↓ →"], @"label": @"SELECT"},
        @{@"name": @"footerPlay", @"keys": @[@"ENTER"], @"mouse": @YES, @"label": @"PLAY"},
        @{@"name": @"footerBack", @"keys": @[@"ESC"], @"label": @"BACK"},
    ];
    BBLayoutControlHints(self, hints, self.size.width / 2.0, 38.0, 12.5, 12.5, 14.0);
}

#pragma mark - Selection

- (void)refreshSelection {
    for (NSInteger i = 0; i < (NSInteger)self.cells.count; i++) {
        BOOL selected = (i == self.selected);
        SKSpriteNode *cell = self.cells[i];
        SKLabelNode *label = self.cellLabels[i];

        cell.texture = selected ? self.cellSelectedTex : self.cellNormalTex;
        cell.xScale = selected ? 1.08 : 1.0;
        cell.yScale = selected ? 1.08 : 1.0;

        label.text = [NSString stringWithFormat:@"%ld", (long)(i + 1)];
        label.fontColor = selected ? BBHex(0x2B1A00, 0.96) : BBHex(0xDCE7FF, 1.0);
        label.position = CGPointMake(cell.position.x, cell.position.y - (selected ? 0.6 : 0.5));
        label.zPosition = selected ? 15 : 13;
    }
    SKSpriteNode *selCell = self.cells[self.selected];
    self.selectedGlow.position = selCell.position;
    // pop the newly selected glow gently
    [self.selectedGlow removeActionForKey:@"pop"];
    [self.selectedGlow runAction:[SKAction sequence:@[
        [SKAction scaleTo:1.18 duration:0.08],
        [SKAction scaleTo:1.0 duration:0.12],
    ]] withKey:@"pop"];
}

#pragma mark - Actions

- (void)playSelectedLevel {
    GameSettings *settings = [GameSettings shared];
    GameScene *game = [[GameScene alloc] initWithSize:self.size
                                                 level:self.selected + 1
                                            difficulty:settings.difficulty
                                        characterIndex:settings.characterIndex
                                            totalScore:0];
    game.scaleMode = SKSceneScaleModeResizeFill;
    [[AudioEngine shared] playSFX:BBSFXSelect];
    [[AudioEngine shared] startMusicForDifficulty:settings.difficulty];
    [self.view presentScene:game transition:[SKTransition crossFadeWithDuration:0.35]];
}

- (void)returnToMenu {
    [[AudioEngine shared] playSFX:BBSFXBack];
    MainMenuScene *next = [[MainMenuScene alloc] initWithSize:self.size];
    next.scaleMode = SKSceneScaleModeResizeFill;
    [self.view presentScene:next transition:[SKTransition crossFadeWithDuration:0.3]];
}

- (void)keyDown:(NSEvent *)event {
    NSInteger row = self.selected / 10;
    NSInteger col = self.selected % 10;
    switch (event.keyCode) {
        case 123: // left
            if (col > 0) self.selected -= 1;
            break;
        case 124: // right
            if (col < 9) self.selected += 1;
            break;
        case 126: // up
            if (row > 0) self.selected -= 10;
            break;
        case 125: // down
            if (row < 9) self.selected += 10;
            break;
        case 36:
        case 49:
            [self playSelectedLevel];
            return;
        case 53:
            [self returnToMenu];
            return;
        default:
            return;
    }
    [[AudioEngine shared] playSFX:BBSFXSelect];
    [self refreshSelection];
}

#pragma mark - Mouse (menus only — gameplay stays keyboard-driven)

- (NSInteger)cellIndexAtPoint:(CGPoint)point {
    CGFloat half = kCellSize / 2.0 + 2.0;
    for (NSInteger i = 0; i < (NSInteger)self.cells.count; i++) {
        CGPoint c = self.cells[i].position;
        if (fabs(point.x - c.x) <= half && fabs(point.y - c.y) <= half) return i;
    }
    return NSNotFound;
}

- (void)mouseMoved:(NSEvent *)event {
    CGPoint p = BBScenePointForEvent(self, event);
    NSInteger idx = [self cellIndexAtPoint:p];
    if (idx == NSNotFound || idx == self.selected) return;
    self.selected = idx;
    [self refreshSelection];
    [[AudioEngine shared] playSFX:BBSFXSelect];
}

- (void)mouseDown:(NSEvent *)event {
    CGPoint p = BBScenePointForEvent(self, event);
    NSInteger idx = [self cellIndexAtPoint:p];
    if (idx == NSNotFound) return;
    if (idx != self.selected) {
        self.selected = idx;
        [self refreshSelection];
    }
    [self playSelectedLevel];
}

@end
