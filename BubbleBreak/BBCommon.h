#ifndef BBCommon_h
#define BBCommon_h

#import <Cocoa/Cocoa.h>
#import <SpriteKit/SpriteKit.h>
#include <math.h>

typedef NS_ENUM(NSInteger, BBDifficulty) {
    BBDifficultyEasy = 0,
    BBDifficultyMedium = 1,
    BBDifficultyHard = 2,
};

typedef NS_ENUM(NSInteger, BBShapeType) {
    BBShapeCircle = 0,
    BBShapeHexagon = 1,
    BBShapeStar = 2,
    BBShapeDiamond = 3,
    BBShapeHeart = 4,
    BBShapeBlob = 5,
    BBShapeCount = 6,
};

typedef NS_ENUM(NSInteger, BBSFXType) {
    BBSFXShoot = 0,
    BBSFXSplit,
    BBSFXPop,
    BBSFXHurt,
    BBSFXWin,
    BBSFXLose,
    BBSFXSelect,
    BBSFXBack,
};

static inline NSColor *BBColor(CGFloat r, CGFloat g, CGFloat b, CGFloat a) {
    return [NSColor colorWithCalibratedRed:r green:g blue:b alpha:a];
}

static inline uint32_t BBNextRandom(uint32_t *state) {
    *state = (*state * 1664525u) + 1013904223u;
    return *state;
}

static inline CGFloat BBRandomFloat(uint32_t *state) {
    return (CGFloat)(BBNextRandom(state) >> 8) / (CGFloat)(1u << 24);
}

static inline NSString *BBDifficultyName(BBDifficulty d) {
    switch (d) {
        case BBDifficultyEasy: return @"EASY";
        case BBDifficultyMedium: return @"MEDIUM";
        default: return @"HARD";
    }
}

static inline NSString *BBFormatTime(NSTimeInterval seconds) {
    NSInteger s = (NSInteger)ceil(MAX(0.0, seconds));
    return [NSString stringWithFormat:@"%ld:%02ld", (long)(s / 60), (long)(s % 60)];
}

static inline SKLabelNode *BBMakeLabel(NSString *font, CGFloat size, NSColor *color) {
    SKLabelNode *l = [SKLabelNode labelNodeWithFontNamed:font];
    l.fontSize = size;
    l.fontColor = color;
    l.verticalAlignmentMode = SKLabelVerticalAlignmentModeCenter;
    l.horizontalAlignmentMode = SKLabelHorizontalAlignmentModeCenter;
    return l;
}

static inline CGFloat BBClamp(CGFloat v, CGFloat lo, CGFloat hi) {
    return v < lo ? lo : (v > hi ? hi : v);
}

// Converts a mouse event's window location into scene coordinates.
// NSView's convertPoint:fromView:nil handles the window-base → view (flipped) step,
// then SKView converts view space into scene space.
static inline CGPoint BBScenePointForEvent(SKScene *scene, NSEvent *event) {
    SKView *view = scene.view;
    if (!view) return event.locationInWindow;
    NSPoint viewPoint = [view convertPoint:event.locationInWindow fromView:nil];
    return [view convertPoint:viewPoint toScene:scene];
}

#define BB_FONT_HEAVY @"AvenirNext-Heavy"
#define BB_FONT_BOLD @"AvenirNext-Bold"
#define BB_FONT_DEMI @"AvenirNext-DemiBold"
#define BB_FONT_MEDIUM @"AvenirNext-Medium"
#define BB_FONT_REGULAR @"AvenirNext-Regular"

#define BB_SCENE_WIDTH 1024.0
#define BB_SCENE_HEIGHT 768.0
#define BB_HUD_HEIGHT 70.0
#define BB_FLOOR_Y 24.0

#endif
