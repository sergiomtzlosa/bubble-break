#import "CharacterCatalog.h"
#import "BBShapes.h"
#import "BBTheme.h"
#import <math.h>

@implementation BBCharacter
@end

#pragma mark - CG drawing helpers (y-up, coordinates relative to character center)

static void BBDrawRounded(CGContextRef ctx, CGRect rect, CGFloat radius, NSArray<NSColor *> *fill,
                          NSColor *outline, CGFloat lineWidth) {
    CGPathRef p = CGPathCreateWithRoundedRect(rect, radius, radius, NULL);
    if (fill.count == 1) {
        CGContextAddPath(ctx, p);
        CGContextSetFillColorWithColor(ctx, [fill[0] CGColor]);
        CGContextFillPath(ctx);
    } else if (fill.count > 1) {
        BBFillLinearGradient(ctx, p, fill, NULL,
                             CGPointMake(CGRectGetMidX(rect), CGRectGetMaxY(rect)),
                             CGPointMake(CGRectGetMidX(rect), CGRectGetMinY(rect)));
    }
    if (outline) {
        CGContextAddPath(ctx, p);
        CGContextSetStrokeColorWithColor(ctx, [outline CGColor]);
        CGContextSetLineWidth(ctx, lineWidth);
        CGContextStrokePath(ctx);
    }
    CGPathRelease(p);
}

static void BBDrawSphere(CGContextRef ctx, CGPoint c, CGFloat r, NSColor *light, NSColor *mid,
                         NSColor *dark, NSColor *outline, CGFloat lw) {
    CGPathRef p = CGPathCreateWithEllipseInRect(CGRectMake(c.x - r, c.y - r, r * 2.0, r * 2.0), NULL);
    CGContextSaveGState(ctx);
    CGContextAddPath(ctx, p);
    CGContextClip(ctx);
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    NSArray *cgs = @[(__bridge id)[light CGColor], (__bridge id)[mid CGColor], (__bridge id)[dark CGColor]];
    CGFloat locs[3] = {0.0, 0.42, 1.0};
    CGGradientRef g = CGGradientCreateWithColors(space, (__bridge CFArrayRef)cgs, locs);
    if (g) {
        CGContextDrawRadialGradient(ctx, g,
                                    CGPointMake(c.x - r * 0.36, c.y + r * 0.36), 0,
                                    CGPointMake(c.x + r * 0.28, c.y - r * 0.28), r * 1.75,
                                    kCGGradientDrawsBeforeStartLocation | kCGGradientDrawsAfterEndLocation);
        CGGradientRelease(g);
    }
    CGColorSpaceRelease(space);
    CGContextRestoreGState(ctx);
    if (outline) {
        CGContextAddPath(ctx, p);
        CGContextSetStrokeColorWithColor(ctx, [outline CGColor]);
        CGContextSetLineWidth(ctx, lw);
        CGContextStrokePath(ctx);
    }
    CGPathRelease(p);
}

static CGMutablePathRef BBCreateFlamePath(void) {
    CGMutablePathRef f = CGPathCreateMutable();
    CGPathMoveToPoint(f, NULL, 0.0, 0.0);
    CGPathAddCurveToPoint(f, NULL, -9.0, 1.0, -9.5, 7.0, -5.8, 10.5);
    CGPathAddCurveToPoint(f, NULL, -6.6, 6.8, -3.6, 6.4, -2.4, 9.2);
    CGPathAddCurveToPoint(f, NULL, -2.2, 13.0, -0.4, 16.0, 1.6, 17.5);
    CGPathAddCurveToPoint(f, NULL, 0.8, 13.5, 4.8, 12.0, 6.2, 7.5);
    CGPathAddCurveToPoint(f, NULL, 8.6, 3.5, 6.4, 0.6, 0.0, 0.0);
    CGPathCloseSubpath(f);
    return f;
}

static CGMutablePathRef BBCreateBowLoop(CGFloat sign) {
    CGMutablePathRef l = CGPathCreateMutable();
    CGPathMoveToPoint(l, NULL, sign * -0.5, 35.5);
    CGPathAddLineToPoint(l, NULL, sign * -14.5, 41.2);
    CGPathAddQuadCurveToPoint(l, NULL, sign * -16.6, 36.8, sign * -13.2, 33.4);
    CGPathAddLineToPoint(l, NULL, sign * -0.5, 34.8);
    CGPathCloseSubpath(l);
    return l;
}

static void BBDrawCharacter(CGContextRef ctx, CGSize size, BBCharacter *ch, BBCharacterPose pose) {
    NSColor *body = ch.bodyColor;
    NSColor *accent = ch.accentColor;
    NSColor *outline = BBShade(body, -0.62);
    NSColor *dark = BBShade(body, -0.34);
    NSColor *light = BBShade(body, 0.38);

    // Walk cycle: stride +1 = right leg forward / left leg lifted, -1 = the mirror,
    // 0 = idle. While walking the upper body leans toward +x (the facing side) and bobs.
    CGFloat stride = 0.0;
    if (pose == BBCharacterPoseWalkA) stride = 1.0;
    else if (pose == BBCharacterPoseWalkB) stride = -1.0;
    BOOL walking = (stride != 0.0);
    CGFloat bob = walking ? (pose == BBCharacterPoseWalkA ? 1.5 : 0.5) : 0.0;
    CGFloat lean = walking ? 0.085 : 0.0;

    CGContextSaveGState(ctx);
    CGContextTranslateCTM(ctx, size.width / 2.0, 38.5);
    CGContextScaleCTM(ctx, 0.92, 0.92);

    // ground shadow
    CGContextSetFillColorWithColor(ctx, BBHex(0x000000, 0.16).CGColor);
    CGContextFillEllipseInRect(ctx, CGRectMake(-26, -40, 52, 11));
    CGContextSetFillColorWithColor(ctx, BBHex(0x000000, 0.24).CGColor);
    CGContextFillEllipseInRect(ctx, CGRectMake(-19, -39.5, 38, 8));

    // legs + boots (the stride spreads them apart; the trailing leg lifts off the ground)
    for (int side = -1; side <= 1; side += 2) {
        CGFloat dx = side * 5.4 * stride;
        CGFloat lift = (side * stride < 0.0) ? 3.6 : 0.0;
        CGContextSaveGState(ctx);
        CGContextTranslateCTM(ctx, dx, lift);
        BBDrawRounded(ctx, CGRectMake(side * 8.5 - 4.6, -27.5, 9.2, 15.0), 4.2,
                      @[BBShade(body, -0.05), dark], outline, 1.8);
        BBDrawRounded(ctx, CGRectMake(side * 10.5 - 8.8, -36.5, 17.6, 11.5), 5.6,
                      @[BBShade(accent, 0.35), accent, BBShade(accent, -0.22)], BBShade(accent, -0.62), 1.9);
        CGContextRestoreGState(ctx);
    }

    // upper body group: rises with the bob and leans forward around the hips
    CGContextSaveGState(ctx);
    CGContextTranslateCTM(ctx, 0.0, -24.0);
    CGContextRotateCTM(ctx, -lean);
    CGContextTranslateCTM(ctx, 0.0, 24.0 + bob);

    // arms (swing opposite to the legs)
    for (int side = -1; side <= 1; side += 2) {
        CGContextSaveGState(ctx);
        CGContextTranslateCTM(ctx, side * 18.0, -8.0);
        CGContextRotateCTM(ctx, side * (-0.42 - stride * 0.34));
        BBDrawRounded(ctx, CGRectMake(-4.6, -10.5, 9.2, 21.0), 4.6, @[light, body, dark], outline, 1.8);
        CGContextRestoreGState(ctx);
    }

    // body
    BBDrawRounded(ctx, CGRectMake(-17.0, -22.5, 34.0, 32.5), 14.5,
                  @[light, body, BBShade(body, -0.18), dark], outline, 2.2);
    CGContextSaveGState(ctx);
    CGContextTranslateCTM(ctx, -8.0, 2.2);
    CGContextRotateCTM(ctx, -0.5);
    CGContextSetFillColorWithColor(ctx, BBHex(0xFFFFFF, 0.20).CGColor);
    CGContextFillEllipseInRect(ctx, CGRectMake(-5.5, -1.8, 11.0, 3.6));
    CGContextRestoreGState(ctx);

    // chest emblem
    CGPoint ec = CGPointMake(0.0, -5.4);
    BBDrawSphere(ctx, ec, 7.0, BBShade(accent, 0.55), accent, BBShade(accent, -0.30), BBShade(accent, -0.62), 1.8);
    CGContextSetFillColorWithColor(ctx, BBHex(0xFFFFFF, 0.75).CGColor);
    CGContextFillEllipseInRect(ctx, CGRectMake(ec.x - 3.4, ec.y + 1.4, 3.6, 2.4));

    // head
    BBDrawSphere(ctx, CGPointMake(0.0, 16.0), 17.0, light, body, dark, outline, 2.2);
    CGContextSaveGState(ctx);
    CGContextTranslateCTM(ctx, -7.5, 25.5);
    CGContextRotateCTM(ctx, -0.55);
    CGContextSetFillColorWithColor(ctx, BBHex(0xFFFFFF, 0.28).CGColor);
    CGContextFillEllipseInRect(ctx, CGRectMake(-6.5, -2.2, 13.0, 4.4));
    CGContextRestoreGState(ctx);

    // ear pieces
    for (int side = -1; side <= 1; side += 2) {
        BBDrawSphere(ctx, CGPointMake(side * 16.5, 14.5), 5.4, BBShade(accent, 0.45), accent,
                     BBShade(accent, -0.28), BBShade(accent, -0.60), 1.8);
    }

    // visor
    CGRect visorRect = CGRectMake(-11.5, 8.6, 23.0, 12.8);
    CGPathRef visor = CGPathCreateWithRoundedRect(visorRect, 6.0, 6.0, NULL);
    BBFillLinearGradient(ctx, visor, @[BBHex(0x2B3B6E, 1), BBHex(0x0D1430, 1), BBHex(0x070A1C, 1)], NULL,
                         CGPointMake(0, CGRectGetMaxY(visorRect)), CGPointMake(0, CGRectGetMinY(visorRect)));
    CGContextSaveGState(ctx);
    CGContextAddPath(ctx, visor);
    CGContextClip(ctx);
    // glowing eyes
    CGContextSetShadowWithColor(ctx, CGSizeZero, 4.0, BBHex(0x8FE8FF, 0.95).CGColor);
    CGContextSetFillColorWithColor(ctx, BBHex(0xE9FBFF, 1.0).CGColor);
    CGContextFillEllipseInRect(ctx, CGRectMake(-5.8 - 1.9, 16.0 - 2.5, 3.8, 5.0));
    CGContextFillEllipseInRect(ctx, CGRectMake(5.8 - 1.9, 16.0 - 2.5, 3.8, 5.0));
    // smile
    CGMutablePathRef smile = CGPathCreateMutable();
    CGPathMoveToPoint(smile, NULL, -3.6, 12.6);
    CGPathAddQuadCurveToPoint(smile, NULL, 0.0, 10.4, 3.6, 12.6);
    CGContextAddPath(ctx, smile);
    CGContextSetStrokeColorWithColor(ctx, BBHex(0xBFF1FF, 0.9).CGColor);
    CGContextSetLineWidth(ctx, 1.5);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGContextStrokePath(ctx);
    CGPathRelease(smile);
    CGContextRestoreGState(ctx);
    CGContextAddPath(ctx, visor);
    CGContextSetStrokeColorWithColor(ctx, BBHex(0x03050F, 0.95).CGColor);
    CGContextSetLineWidth(ctx, 2.0);
    CGContextStrokePath(ctx);
    // visor reflection streak
    CGContextSaveGState(ctx);
    CGContextTranslateCTM(ctx, -6.2, 19.4);
    CGContextRotateCTM(ctx, -0.42);
    CGContextSetFillColorWithColor(ctx, BBHex(0xFFFFFF, 0.30).CGColor);
    CGContextFillEllipseInRect(ctx, CGRectMake(-4.6, -1.3, 9.2, 2.6));
    CGContextRestoreGState(ctx);

    // accessories
    switch (ch.accessory) {
        case 0: { // Bolt: antenna + glowing ball
            BBDrawGlow(ctx, CGPointMake(0, 39.8), 11, BBAlpha(accent, 0.55));
            BBDrawRounded(ctx, CGRectMake(-1.7, 32.5, 3.4, 7.5), 1.7,
                          @[BBShade(accent, 0.3), BBShade(accent, -0.1)], BBShade(accent, -0.5), 1.2);
            BBDrawSphere(ctx, CGPointMake(0, 39.8), 4.3, BBShade(accent, 0.55), accent,
                         BBShade(accent, -0.35), BBShade(accent, -0.55), 1.6);
            break;
        }
        case 1: { // Ember: flame tuft
            BBDrawGlow(ctx, CGPointMake(0, 37), 15, BBHex(0xFF8A2B, 0.42));
            CGContextSaveGState(ctx);
            CGContextTranslateCTM(ctx, 0.0, 29.0);
            CGMutablePathRef flame = BBCreateFlamePath();
            BBFillLinearGradient(ctx, flame, @[BBHex(0xFF5A1F, 1), BBHex(0xFFA62E, 1), BBHex(0xFFE36B, 1)],
                                 NULL, CGPointMake(0, 17.5), CGPointMake(0, 0));
            CGContextAddPath(ctx, flame);
            CGContextSetStrokeColorWithColor(ctx, BBHex(0xB3300A, 0.9).CGColor);
            CGContextSetLineWidth(ctx, 1.8);
            CGContextStrokePath(ctx);
            CGContextTranslateCTM(ctx, 0.3, 0.8);
            CGContextScaleCTM(ctx, 0.52, 0.52);
            CGContextTranslateCTM(ctx, -0.3, -0.8);
            CGContextAddPath(ctx, flame);
            CGContextSetFillColorWithColor(ctx, BBHex(0xFFF3B0, 0.92).CGColor);
            CGContextFillPath(ctx);
            CGPathRelease(flame);
            CGContextRestoreGState(ctx);
            break;
        }
        case 2: { // Mint: cap
            NSColor *capOutline = BBShade(accent, -0.55);
            CGContextSaveGState(ctx);
            CGContextClipToRect(ctx, CGRectMake(-22, 28.5, 44, 24));
            CGPathRef dome = CGPathCreateWithEllipseInRect(CGRectMake(-18.5, 16.0, 37.0, 25.0), NULL);
            BBFillLinearGradient(ctx, dome, @[BBShade(accent, 0.30), accent, BBShade(accent, -0.20)], NULL,
                                 CGPointMake(0, 41.0), CGPointMake(0, 28.5));
            CGContextAddPath(ctx, dome);
            CGContextSetStrokeColorWithColor(ctx, [capOutline CGColor]);
            CGContextSetLineWidth(ctx, 2.0);
            CGContextStrokePath(ctx);
            CGPathRelease(dome);
            CGContextRestoreGState(ctx);
            BBDrawRounded(ctx, CGRectMake(-17.8, 27.2, 35.6, 5.2), 2.6,
                          @[BBShade(accent, -0.08), BBShade(accent, -0.30)], capOutline, 1.8);
            CGContextSaveGState(ctx);
            CGContextTranslateCTM(ctx, 10.5, 27.6);
            CGContextRotateCTM(ctx, -0.10);
            BBDrawRounded(ctx, CGRectMake(-14.5, -2.8, 31.0, 5.6), 2.8,
                          @[BBShade(accent, -0.12), BBShade(accent, -0.36)], capOutline, 1.8);
            CGContextRestoreGState(ctx);
            BBDrawSphere(ctx, CGPointMake(0, 40.2), 2.6, BBShade(accent, 0.5), accent,
                         BBShade(accent, -0.35), capOutline, 1.5);
            break;
        }
        case 3: { // Nova: star
            CGPoint sc = CGPointMake(0.0, 38.5);
            BBDrawGlow(ctx, sc, 16, BBAlpha(accent, 0.50));
            CGContextSaveGState(ctx);
            CGContextTranslateCTM(ctx, sc.x, sc.y);
            CGContextRotateCTM(ctx, 0.14);
            CGPathRef star = BBCreateShapePath(BBShapeStar, 7.6, 99);
            BBFillLinearGradient(ctx, star, @[BBHex(0xFFFBDD, 1), BBHex(0xFFE169, 1), BBHex(0xE39C12, 1)], NULL,
                                 CGPointMake(0, 8), CGPointMake(0, -8));
            CGContextAddPath(ctx, star);
            CGContextSetStrokeColorWithColor(ctx, BBHex(0x9A5B00, 0.9).CGColor);
            CGContextSetLineWidth(ctx, 1.8);
            CGContextStrokePath(ctx);
            CGPathRelease(star);
            CGContextRestoreGState(ctx);
            break;
        }
        case 4: { // Sunny: halo
            CGContextSaveGState(ctx);
            CGContextSetShadowWithColor(ctx, CGSizeZero, 5.0, BBHex(0xFFF2A8, 0.85).CGColor);
            CGContextAddEllipseInRect(ctx, CGRectMake(-14.5, 36.2, 29.0, 9.0));
            CGContextSetStrokeColorWithColor(ctx, BBHex(0xFFF3B8, 1.0).CGColor);
            CGContextSetLineWidth(ctx, 3.2);
            CGContextStrokePath(ctx);
            CGContextRestoreGState(ctx);
            CGContextAddEllipseInRect(ctx, CGRectMake(-14.5, 36.2, 29.0, 9.0));
            CGContextSetStrokeColorWithColor(ctx, BBHex(0xFFFDEB, 0.9).CGColor);
            CGContextSetLineWidth(ctx, 1.3);
            CGContextStrokePath(ctx);
            break;
        }
        case 5: { // Rosa: bow
            NSColor *bowOutline = BBShade(accent, -0.5);
            for (int side = -1; side <= 1; side += 2) {
                CGMutablePathRef loop = BBCreateBowLoop(side);
                BBFillLinearGradient(ctx, loop, @[BBShade(accent, 0.40), accent, BBShade(accent, -0.18)], NULL,
                                     CGPointMake(0, 41.5), CGPointMake(0, 33.4));
                CGContextAddPath(ctx, loop);
                CGContextSetStrokeColorWithColor(ctx, [bowOutline CGColor]);
                CGContextSetLineWidth(ctx, 1.8);
                CGContextStrokePath(ctx);
                CGPathRelease(loop);
            }
            BBDrawSphere(ctx, CGPointMake(0, 35.2), 3.4, BBShade(accent, 0.5), accent,
                         BBShade(accent, -0.30), bowOutline, 1.6);
            break;
        }
        default:
            break;
    }

    CGContextRestoreGState(ctx); // upper body group (bob + lean)
    CGContextRestoreGState(ctx);
}

#pragma mark - Catalog

@implementation CharacterCatalog

+ (NSArray<BBCharacter *> *)characters {
    static NSArray<BBCharacter *> *chars;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableArray *list = [NSMutableArray array];
        NSArray<NSDictionary *> *defs = @[
            @{@"name": @"Bolt",  @"tagline": @"The Spark",      @"body": @0x2F9BFF, @"accent": @0xFFD24A, @"acc": @0},
            @{@"name": @"Ember", @"tagline": @"The Hotshot",    @"body": @0xFF7A2E, @"accent": @0xFFD447, @"acc": @1},
            @{@"name": @"Mint",  @"tagline": @"The Cool One",   @"body": @0x34D186, @"accent": @0xF4F9E9, @"acc": @2},
            @{@"name": @"Nova",  @"tagline": @"The Stargazer",  @"body": @0x9B6BFF, @"accent": @0xFFE169, @"acc": @3},
            @{@"name": @"Sunny", @"tagline": @"The Sunshine",   @"body": @0xFFD23F, @"accent": @0xFFFBD6, @"acc": @4},
            @{@"name": @"Rosa",  @"tagline": @"The Sweetheart", @"body": @0xFF6FA5, @"accent": @0xFFD6E8, @"acc": @5},
        ];
        for (NSDictionary *d in defs) {
            BBCharacter *c = [BBCharacter new];
            c.name = d[@"name"];
            c.tagline = d[@"tagline"];
            c.bodyColor = BBHex([d[@"body"] unsignedIntValue], 1.0);
            c.accentColor = BBHex([d[@"accent"] unsignedIntValue], 1.0);
            c.accessory = [d[@"acc"] integerValue];
            [list addObject:c];
        }
        chars = list;
    });
    return chars;
}

+ (BBCharacter *)characterAtIndex:(NSInteger)index {
    NSArray<BBCharacter *> *chars = [self characters];
    NSInteger n = (NSInteger)chars.count;
    return chars[((index % n) + n) % n];
}

+ (NSString *)nameAtIndex:(NSInteger)index {
    return [self characterAtIndex:index].name;
}

+ (SKTexture *)textureAtIndex:(NSInteger)index pose:(BBCharacterPose)pose {
    static NSMutableArray<NSMutableArray<SKTexture *> *> *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        cache = [NSMutableArray array];
        for (NSInteger p = 0; p < BBCharacterPoseCount; p++) {
            NSMutableArray<SKTexture *> *row = [NSMutableArray array];
            for (BBCharacter *ch in [self characters]) {
                CGSize size = CGSizeMake(BB_CHAR_WIDTH, BB_CHAR_HEIGHT);
                BBCharacterPose poseValue = (BBCharacterPose)p;
                SKTexture *tex = BBTextureFromBlockScaled(size, 5.0, ^(CGContextRef ctx, CGSize s) {
                    BBDrawCharacter(ctx, s, ch, poseValue);
                });
                [row addObject:tex];
            }
            [cache addObject:row];
        }
    });
    NSInteger n = (NSInteger)cache.firstObject.count;
    NSInteger charIdx = ((index % n) + n) % n;
    NSInteger poseIdx = ((pose % BBCharacterPoseCount) + BBCharacterPoseCount) % BBCharacterPoseCount;
    return cache[poseIdx][charIdx];
}

+ (SKTexture *)textureAtIndex:(NSInteger)index {
    return [self textureAtIndex:index pose:BBCharacterPoseIdle];
}

+ (SKNode *)characterNodeAtIndex:(NSInteger)index {
    SKSpriteNode *node = [SKSpriteNode spriteNodeWithTexture:[self textureAtIndex:index]
                                                       size:CGSizeMake(BB_CHAR_WIDTH, BB_CHAR_HEIGHT)];
    node.name = @"character";
    return node;
}

@end
