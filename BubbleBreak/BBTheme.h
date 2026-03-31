#ifndef BBTheme_h
#define BBTheme_h

#import <Cocoa/Cocoa.h>
#import <SpriteKit/SpriteKit.h>
#import "BBCommon.h"

// Draw block for offscreen CoreGraphics rendering.
// Coordinates are unflipped: origin bottom-left, y grows upward (same as SpriteKit).
typedef void (^BBDrawBlock)(CGContextRef ctx, CGSize size);

#pragma mark - Color helpers

NSColor *BBHex(uint32_t rgb, CGFloat alpha);
NSColor *BBAlpha(NSColor *color, CGFloat alpha);
NSColor *BBMix(NSColor *a, NSColor *b, CGFloat t);      // RGB mix, keeps a's alpha
NSColor *BBShade(NSColor *color, CGFloat amount);       // -1 = to black, +1 = to white

#pragma mark - CoreGraphics drawing helpers

// Linear gradient clipped to `clip` (or the current clip when NULL).
void BBFillLinearGradient(CGContextRef ctx, CGPathRef clip, NSArray<NSColor *> *colors,
                          const CGFloat *locations, CGPoint start, CGPoint end);
// Radial gradient centered at `center`, first stop at r=0, last stop at r=radius.
void BBFillRadialGradient(CGContextRef ctx, CGPoint center, CGFloat radius,
                          NSArray<NSColor *> *colors, const CGFloat *locations);
// Soft round glow: color at center fading to transparent at `radius`.
void BBDrawGlow(CGContextRef ctx, CGPoint center, CGFloat radius, NSColor *color);
// Four-point twinkle star.
void BBDrawSparkle(CGContextRef ctx, CGPoint center, CGFloat size, NSColor *color);
// Single line of text; origin is the left end of the baseline.
void BBDrawText(CGContextRef ctx, NSString *text, NSString *fontName, CGFloat fontSize,
                NSColor *color, CGPoint origin);
CGSize BBMeasureText(NSString *text, NSString *fontName, CGFloat fontSize);

#pragma mark - Bitmap textures (2x pixel density)

CGImageRef BBCreateCGImage(CGSize size, BBDrawBlock block); // Create rule, 2x pixels
CGImageRef BBCreateCGImageScaled(CGSize size, CGFloat scale, BBDrawBlock block); // Create rule
SKTexture *BBTextureFromBlock(CGSize size, BBDrawBlock block); // 2x pixels
SKTexture *BBTextureFromBlockScaled(CGSize size, CGFloat scale, BBDrawBlock block);
SKSpriteNode *BBSpriteFromBlock(CGSize size, BBDrawBlock block); // sprite size = logical size
SKSpriteNode *BBSpriteFromBlockScaled(CGSize size, CGFloat scale, BBDrawBlock block);

#pragma mark - Reusable art

// Soft radial glow sprite of the given radius (tinted `color`).
SKSpriteNode *BBGlowSprite(CGFloat radius, NSColor *color);
// Vertical gradient pill (top -> bottom colors) with glossy sheen and optional border.
SKTexture *BBPillTexture(CGSize size, CGFloat cornerRadius, NSColor *top, NSColor *bottom, NSColor *border);
// Glassy dark navy panel with sheen and highlight border.
SKSpriteNode *BBPanelSprite(CGSize size, CGFloat cornerRadius);
// Full-screen edge darkening overlay (transparent center).
SKSpriteNode *BBVignetteSprite(CGSize size);
// Big hero title rendered from real glyph outlines: gradient fill, gloss, drop shadow, glow.
// The returned sprite's size is its logical texture size and the text is centered.
SKSpriteNode *BBGradientTitleSprite(NSString *text, CGFloat fontSize, NSArray<NSColor *> *colors, NSColor *glowColor);
// Glossy heart icon for lives.
SKSpriteNode *BBHeartSprite(CGFloat radius, BOOL filled);
// Keyboard keycap pill with a centered label. The label is stacked above the pill
// (zPosition 1 vs 0) so it stays readable even if sibling order is ignored.
SKNode *BBKeycapNode(NSString *text, CGFloat fontSize);
// Mouse icon in the same pill style as a keycap, left button lit (click hint / legend).
SKNode *BBMouseIconNode(CGFloat fontSize);
// Lays out a centered horizontal row of control hints at `y` in `parent`'s coordinates.
// Each hint: @{@"keys": @[@"← →", ...], @"mouse": @YES (optional), @"label": @"MOVE",
//              @"name": @"footerMove" (optional node-name prefix)}.
// Returns the total width of the row.
CGFloat BBLayoutControlHints(SKNode *parent, NSArray<NSDictionary<NSString *, id> *> *hints,
                             CGFloat centerX, CGFloat y, CGFloat keyFont, CGFloat labelFont,
                             CGFloat zPosition);
// Full-screen animated starfield background.
// lively=YES adds soap-bubble bokeh + drifting translucent bubbles (menus).
SKNode *BBMakeSpaceBackground(CGSize size, BOOL lively, uint32_t seed);

#endif
