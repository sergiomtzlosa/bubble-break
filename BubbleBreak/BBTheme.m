#import "BBTheme.h"
#import "BBShapes.h"
#import <CoreText/CoreText.h>
#import <math.h>

#pragma mark - Colors

NSColor *BBHex(uint32_t rgb, CGFloat alpha) {
    return [NSColor colorWithSRGBRed:((rgb >> 16) & 0xFF) / 255.0
                               green:((rgb >> 8) & 0xFF) / 255.0
                                blue:(rgb & 0xFF) / 255.0
                               alpha:alpha];
}

NSColor *BBAlpha(NSColor *color, CGFloat alpha) {
    return [color colorWithAlphaComponent:alpha];
}

static NSColor *BBSRGB(NSColor *c) {
    NSColor *s = [c colorUsingColorSpace:[NSColorSpace sRGBColorSpace]];
    return s ?: [NSColor colorWithSRGBRed:0 green:0 blue:0 alpha:c.alphaComponent];
}

NSColor *BBMix(NSColor *a, NSColor *b, CGFloat t) {
    NSColor *ca = BBSRGB(a);
    NSColor *cb = BBSRGB(b);
    t = BBClamp(t, 0.0, 1.0);
    return [NSColor colorWithSRGBRed:ca.redComponent + (cb.redComponent - ca.redComponent) * t
                               green:ca.greenComponent + (cb.greenComponent - ca.greenComponent) * t
                                blue:ca.blueComponent + (cb.blueComponent - ca.blueComponent) * t
                               alpha:ca.alphaComponent];
}

NSColor *BBShade(NSColor *color, CGFloat amount) {
    NSColor *target = (amount < 0)
        ? [NSColor colorWithSRGBRed:0.0 green:0.0 blue:0.02 alpha:1.0]
        : [NSColor colorWithSRGBRed:1.0 green:1.0 blue:1.0 alpha:1.0];
    NSColor *mixed = BBMix(color, target, fabs(amount));
    return BBAlpha(mixed, color.alphaComponent);
}

#pragma mark - CoreGraphics helpers

void BBFillLinearGradient(CGContextRef ctx, CGPathRef clip, NSArray<NSColor *> *colors,
                          const CGFloat *locations, CGPoint start, CGPoint end) {
    if (colors.count == 0) return;
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    NSMutableArray *cgs = [NSMutableArray arrayWithCapacity:colors.count];
    for (NSColor *c in colors) [cgs addObject:(__bridge id)[c CGColor]];
    CGGradientRef g = CGGradientCreateWithColors(space, (__bridge CFArrayRef)cgs, locations);
    CGContextSaveGState(ctx);
    if (clip) {
        CGContextAddPath(ctx, clip);
        CGContextClip(ctx);
    }
    if (g) {
        CGContextDrawLinearGradient(ctx, g, start, end,
                                    kCGGradientDrawsBeforeStartLocation | kCGGradientDrawsAfterEndLocation);
        CGGradientRelease(g);
    }
    CGContextRestoreGState(ctx);
    CGColorSpaceRelease(space);
}

void BBFillRadialGradient(CGContextRef ctx, CGPoint center, CGFloat radius,
                          NSArray<NSColor *> *colors, const CGFloat *locations) {
    if (colors.count == 0 || radius <= 0) return;
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    NSMutableArray *cgs = [NSMutableArray arrayWithCapacity:colors.count];
    for (NSColor *c in colors) [cgs addObject:(__bridge id)[c CGColor]];
    CGGradientRef g = CGGradientCreateWithColors(space, (__bridge CFArrayRef)cgs, locations);
    if (g) {
        CGContextDrawRadialGradient(ctx, g, center, 0, center, radius,
                                    kCGGradientDrawsBeforeStartLocation | kCGGradientDrawsAfterEndLocation);
        CGGradientRelease(g);
    }
    CGColorSpaceRelease(space);
}

void BBDrawGlow(CGContextRef ctx, CGPoint center, CGFloat radius, NSColor *color) {
    CGFloat a = color.alphaComponent;
    NSArray<NSColor *> *stops = @[color, BBAlpha(color, a * 0.55), BBAlpha(color, a * 0.18), BBAlpha(color, 0.0)];
    CGFloat locs[4] = {0.0, 0.35, 0.68, 1.0};
    BBFillRadialGradient(ctx, center, radius, stops, locs);
}

void BBDrawSparkle(CGContextRef ctx, CGPoint p, CGFloat s, NSColor *color) {
    if (s <= 0) return;
    CGMutablePathRef path = CGPathCreateMutable();
    CGPathMoveToPoint(path, NULL, p.x, p.y + s);
    CGPathAddQuadCurveToPoint(path, NULL, p.x + s * 0.16, p.y + s * 0.16, p.x + s, p.y);
    CGPathAddQuadCurveToPoint(path, NULL, p.x + s * 0.16, p.y - s * 0.16, p.x, p.y - s);
    CGPathAddQuadCurveToPoint(path, NULL, p.x - s * 0.16, p.y - s * 0.16, p.x - s, p.y);
    CGPathAddQuadCurveToPoint(path, NULL, p.x - s * 0.16, p.y + s * 0.16, p.x, p.y + s);
    CGPathCloseSubpath(path);
    CGContextAddPath(ctx, path);
    CGContextSetFillColorWithColor(ctx, [color CGColor]);
    CGContextFillPath(ctx);
    CGPathRelease(path);
}

void BBDrawText(CGContextRef ctx, NSString *text, NSString *fontName, CGFloat fontSize,
                NSColor *color, CGPoint origin) {
    CTFontRef font = CTFontCreateWithName((__bridge CFStringRef)fontName, fontSize, NULL);
    if (!font) return;
    NSDictionary *attrs = @{
        (__bridge NSString *)kCTFontAttributeName: (__bridge id)font,
        (__bridge NSString *)kCTForegroundColorAttributeName: (__bridge id)[color CGColor],
    };
    NSAttributedString *as = [[NSAttributedString alloc] initWithString:text attributes:attrs];
    CTLineRef line = CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)as);
    if (line) {
        CGContextSaveGState(ctx);
        CGContextSetTextPosition(ctx, origin.x, origin.y);
        CTLineDraw(line, ctx);
        CGContextRestoreGState(ctx);
        CFRelease(line);
    }
    CFRelease(font);
}

CGSize BBMeasureText(NSString *text, NSString *fontName, CGFloat fontSize) {
    NSFont *font = [NSFont fontWithName:fontName size:fontSize] ?: [NSFont boldSystemFontOfSize:fontSize];
    NSSize s = [text sizeWithAttributes:@{NSFontAttributeName: font}];
    return CGSizeMake(ceil(s.width), ceil(s.height));
}

#pragma mark - Bitmap rendering

CGImageRef BBCreateCGImageScaled(CGSize size, CGFloat scale, BBDrawBlock block) {
    size_t w = (size_t)MAX(1, lround(size.width * scale));
    size_t h = (size_t)MAX(1, lround(size.height * scale));
    CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef ctx = CGBitmapContextCreate(NULL, w, h, 8, 0, cs,
                                             (CGBitmapInfo)kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(cs);
    if (!ctx) return NULL;
    CGContextScaleCTM(ctx, w / MAX(1.0, size.width), h / MAX(1.0, size.height));
    CGContextSetAllowsAntialiasing(ctx, true);
    CGContextSetShouldAntialias(ctx, true);
    CGContextSetShouldSmoothFonts(ctx, true);
    CGContextSetInterpolationQuality(ctx, kCGInterpolationHigh);
    if (block) block(ctx, size);
    CGImageRef image = CGBitmapContextCreateImage(ctx);
    CGContextRelease(ctx);
    return image;
}

CGImageRef BBCreateCGImage(CGSize size, BBDrawBlock block) {
    return BBCreateCGImageScaled(size, 2.0, block);
}

SKTexture *BBTextureFromBlockScaled(CGSize size, CGFloat scale, BBDrawBlock block) {
    CGImageRef image = BBCreateCGImageScaled(size, scale, block);
    if (!image) return nil;
    SKTexture *tex = [SKTexture textureWithCGImage:image];
    CGImageRelease(image);
    tex.filteringMode = SKTextureFilteringLinear;
    return tex;
}

SKTexture *BBTextureFromBlock(CGSize size, BBDrawBlock block) {
    SKTexture *tex = BBTextureFromBlockScaled(size, 2.0, block);
    return tex ?: [SKTexture textureWithImageNamed:@"missing"];
}

SKSpriteNode *BBSpriteFromBlock(CGSize size, BBDrawBlock block) {
    SKTexture *tex = BBTextureFromBlock(size, block);
    return [SKSpriteNode spriteNodeWithTexture:tex size:size];
}

SKSpriteNode *BBSpriteFromBlockScaled(CGSize size, CGFloat scale, BBDrawBlock block) {
    SKTexture *tex = BBTextureFromBlockScaled(size, scale, block);
    return [SKSpriteNode spriteNodeWithTexture:tex size:size];
}

#pragma mark - Reusable art

SKSpriteNode *BBGlowSprite(CGFloat radius, NSColor *color) {
    CGFloat side = ceil(radius * 2.0);
    return BBSpriteFromBlock(CGSizeMake(side, side), ^(CGContextRef ctx, CGSize size) {
        BBDrawGlow(ctx, CGPointMake(size.width / 2.0, size.height / 2.0), radius, color);
    });
}

SKTexture *BBPillTexture(CGSize size, CGFloat cornerRadius, NSColor *top, NSColor *bottom, NSColor *border) {
    return BBTextureFromBlock(size, ^(CGContextRef ctx, CGSize s) {
        CGRect rect = CGRectInset(CGRectMake(0, 0, s.width, s.height), 1.5, 1.5);
        CGPathRef path = CGPathCreateWithRoundedRect(rect, cornerRadius, cornerRadius, NULL);
        BBFillLinearGradient(ctx, path, @[top, bottom], NULL,
                             CGPointMake(0, s.height), CGPointMake(0, 0));
        // glossy top half
        CGContextSaveGState(ctx);
        CGContextAddPath(ctx, path);
        CGContextClip(ctx);
        BBFillLinearGradient(ctx, NULL, @[BBHex(0xFFFFFF, 0.24), BBHex(0xFFFFFF, 0.02)], NULL,
                             CGPointMake(0, s.height), CGPointMake(0, s.height * 0.50));
        CGContextRestoreGState(ctx);
        if (border) {
            CGContextAddPath(ctx, path);
            CGContextSetStrokeColorWithColor(ctx, [border CGColor]);
            CGContextSetLineWidth(ctx, 2.0);
            CGContextStrokePath(ctx);
        }
        CGPathRelease(path);
    });
}

SKSpriteNode *BBPanelSprite(CGSize size, CGFloat cornerRadius) {
    return BBSpriteFromBlock(size, ^(CGContextRef ctx, CGSize s) {
        CGRect rect = CGRectInset(CGRectMake(0, 0, s.width, s.height), 1.5, 1.5);
        CGPathRef path = CGPathCreateWithRoundedRect(rect, cornerRadius, cornerRadius, NULL);
        BBFillLinearGradient(ctx, path, @[BBHex(0x1C2650, 0.96), BBHex(0x101736, 0.97), BBHex(0x090D22, 0.98)],
                             NULL, CGPointMake(0, s.height), CGPointMake(0, 0));
        CGContextSaveGState(ctx);
        CGContextAddPath(ctx, path);
        CGContextClip(ctx);
        // sheen across the upper third
        BBFillLinearGradient(ctx, NULL, @[BBHex(0xFFFFFF, 0.12), BBHex(0xFFFFFF, 0.0)], NULL,
                             CGPointMake(0, s.height), CGPointMake(0, s.height * 0.62));
        // tinted corner accents
        BBDrawGlow(ctx, CGPointMake(0, s.height), s.height * 0.75, BBHex(0x5B8CFF, 0.16));
        BBDrawGlow(ctx, CGPointMake(s.width, 0), s.height * 0.55, BBHex(0xB05CFF, 0.12));
        CGContextRestoreGState(ctx);
        CGContextAddPath(ctx, path);
        CGContextSetStrokeColorWithColor(ctx, BBHex(0x8FB8FF, 0.50).CGColor);
        CGContextSetLineWidth(ctx, 2.0);
        CGContextStrokePath(ctx);
        CGPathRelease(path);
    });
}

SKSpriteNode *BBVignetteSprite(CGSize size) {
    return BBSpriteFromBlock(size, ^(CGContextRef ctx, CGSize s) {
        CGPoint c = CGPointMake(s.width / 2.0, s.height / 2.0);
        CGFloat radius = hypot(s.width, s.height) * 0.62;
        NSArray<NSColor *> *stops = @[BBHex(0x02030A, 0.0), BBHex(0x02030A, 0.0), BBHex(0x02030A, 0.42), BBHex(0x010208, 0.74)];
        CGFloat locs[4] = {0.0, 0.40, 0.80, 1.0};
        BBFillRadialGradient(ctx, c, radius, stops, locs);
    });
}

SKSpriteNode *BBGradientTitleSprite(NSString *text, CGFloat fontSize, NSArray<NSColor *> *colors, NSColor *glowColor) {
    CTFontRef font = CTFontCreateWithName((__bridge CFStringRef)BB_FONT_HEAVY, fontSize, NULL);
    if (!font) return nil;
    NSAttributedString *as = [[NSAttributedString alloc] initWithString:text
        attributes:@{ (__bridge NSString *)kCTFontAttributeName: (__bridge id)font }];
    CTLineRef line = CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)as);
    CGMutablePathRef glyphs = CGPathCreateMutable();
    if (line) {
        CFArrayRef runs = CTLineGetGlyphRuns(line);
        for (CFIndex r = 0; r < CFArrayGetCount(runs); r++) {
            CTRunRef run = (CTRunRef)CFArrayGetValueAtIndex(runs, r);
            CFDictionaryRef attrs = CTRunGetAttributes(run);
            CTFontRef runFont = (CTFontRef)CFDictionaryGetValue(attrs, kCTFontAttributeName);
            CFIndex n = CTRunGetGlyphCount(run);
            if (n <= 0 || !runFont) continue;
            CGGlyph *gl = malloc(sizeof(CGGlyph) * (size_t)n);
            CGPoint *pos = malloc(sizeof(CGPoint) * (size_t)n);
            CTRunGetGlyphs(run, CFRangeMake(0, 0), gl);
            CTRunGetPositions(run, CFRangeMake(0, 0), pos);
            for (CFIndex i = 0; i < n; i++) {
                CGPathRef gp = CTFontCreatePathForGlyph(runFont, gl[i], NULL);
                if (gp) {
                    CGAffineTransform t = CGAffineTransformMakeTranslation(pos[i].x, pos[i].y);
                    CGPathAddPath(glyphs, &t, gp);
                    CGPathRelease(gp);
                }
            }
            free(gl);
            free(pos);
        }
        CFRelease(line);
    }
    CFRelease(font);

    CGRect bb = CGPathGetBoundingBox(glyphs);
    if (bb.size.width <= 0 || bb.size.height <= 0) {
        CGPathRelease(glyphs);
        return nil;
    }
    CGFloat padX = fontSize * 0.30;
    CGFloat padTop = fontSize * 0.34;
    CGFloat padBottom = fontSize * 0.46;
    CGSize logical = CGSizeMake(ceil(bb.size.width + padX * 2.0), ceil(bb.size.height + padTop + padBottom));
    CGFloat shadowDrop = fontSize * 0.07;
    CGFloat glossMidY = bb.origin.y + bb.size.height * 0.46;

    SKTexture *tex = BBTextureFromBlock(logical, ^(CGContextRef ctx, CGSize size) {
        CGContextSaveGState(ctx);
        CGContextTranslateCTM(ctx, padX - bb.origin.x, padBottom - bb.origin.y);

        // drop shadow
        CGContextSaveGState(ctx);
        CGContextTranslateCTM(ctx, 0, -shadowDrop);
        CGContextAddPath(ctx, glyphs);
        CGContextSetFillColorWithColor(ctx, BBHex(0x02030C, 0.62).CGColor);
        CGContextFillPath(ctx);
        CGContextRestoreGState(ctx);

        // outer glow
        if (glowColor) {
            CGContextSaveGState(ctx);
            CGContextSetShadowWithColor(ctx, CGSizeZero, fontSize * 0.28, [glowColor CGColor]);
            CGContextAddPath(ctx, glyphs);
            CGContextSetFillColorWithColor(ctx, [glowColor CGColor]);
            CGContextFillPath(ctx);
            CGContextRestoreGState(ctx);
        }

        // gradient fill
        BBFillLinearGradient(ctx, glyphs, colors, NULL,
                             CGPointMake(0, bb.origin.y + bb.size.height), CGPointMake(0, bb.origin.y));

        // glossy highlight on the upper part of the letters
        CGContextSaveGState(ctx);
        CGContextAddPath(ctx, glyphs);
        CGContextClip(ctx);
        BBFillLinearGradient(ctx, NULL, @[BBHex(0xFFFFFF, 0.55), BBHex(0xFFFFFF, 0.0)], NULL,
                             CGPointMake(0, bb.origin.y + bb.size.height),
                             CGPointMake(0, glossMidY - bb.size.height * 0.12));
        CGContextRestoreGState(ctx);
        CGContextRestoreGState(ctx);
    });
    CGPathRelease(glyphs);

    return [SKSpriteNode spriteNodeWithTexture:tex size:logical];
}

SKSpriteNode *BBHeartSprite(CGFloat radius, BOOL filled) {
    CGFloat side = ceil(radius * 2.7);
    return BBSpriteFromBlock(CGSizeMake(side, side), ^(CGContextRef ctx, CGSize s) {
        CGContextTranslateCTM(ctx, s.width / 2.0, s.height / 2.0 - radius * 0.04);
        CGPathRef path = BBCreateShapePath(BBShapeHeart, radius, 7);
        if (filled) {
            BBDrawGlow(ctx, CGPointZero, radius * 1.9, BBHex(0xFF4D7E, 0.35));
            BBFillLinearGradient(ctx, path, @[BBHex(0xFF9DBB, 1.0), BBHex(0xFF356E, 1.0)], NULL,
                                 CGPointMake(0, radius), CGPointMake(0, -radius));
            CGContextSaveGState(ctx);
            CGContextAddPath(ctx, path);
            CGContextClip(ctx);
            CGContextSetFillColorWithColor(ctx, BBHex(0xFFFFFF, 0.42).CGColor);
            CGContextFillEllipseInRect(ctx, CGRectMake(-radius * 0.58, radius * 0.26, radius * 0.62, radius * 0.30));
            CGContextRestoreGState(ctx);
            CGContextAddPath(ctx, path);
            CGContextSetStrokeColorWithColor(ctx, BBHex(0x8F0F35, 0.9).CGColor);
            CGContextSetLineWidth(ctx, MAX(1.4, radius * 0.12));
            CGContextStrokePath(ctx);
        } else {
            CGContextAddPath(ctx, path);
            CGContextSetFillColorWithColor(ctx, BBHex(0xFF6B95, 0.13).CGColor);
            CGContextFillPath(ctx);
            CGContextAddPath(ctx, path);
            CGContextSetStrokeColorWithColor(ctx, BBHex(0xFFA3C0, 0.40).CGColor);
            CGContextSetLineWidth(ctx, MAX(1.4, radius * 0.12));
            CGContextStrokePath(ctx);
        }
        CGPathRelease(path);
    });
}

SKNode *BBKeycapNode(NSString *text, CGFloat fontSize) {
    CGSize textSize = BBMeasureText(text, BB_FONT_DEMI, fontSize);
    CGSize pillSize = CGSizeMake(textSize.width + fontSize * 1.5, ceil(fontSize * 2.05));
    SKTexture *tex = BBPillTexture(pillSize, pillSize.height / 2.0 - 1.0,
                                   BBHex(0x3C4E86, 1.0), BBHex(0x1B274C, 1.0), BBHex(0x9FC4FF, 0.85));
    SKSpriteNode *bg = [SKSpriteNode spriteNodeWithTexture:tex size:pillSize];
    bg.zPosition = 0;
    bg.name = @"keycapBg";
    SKLabelNode *label = BBMakeLabel(BB_FONT_DEMI, fontSize, BBHex(0xF4F8FF, 1.0));
    label.text = text;
    label.position = CGPointMake(0, -0.5);
    label.zPosition = 1; // always above the pill background, never sharing its depth
    label.name = @"keycapLabel";
    SKNode *node = [SKNode node];
    [node addChild:bg];
    [node addChild:label];
    return node;
}

SKNode *BBMouseIconNode(CGFloat fontSize) {
    CGSize pillSize = CGSizeMake(ceil(fontSize * 2.4), ceil(fontSize * 2.05));
    SKTexture *tex = BBPillTexture(pillSize, pillSize.height / 2.0 - 1.0,
                                   BBHex(0x3C4E86, 1.0), BBHex(0x1B274C, 1.0), BBHex(0x9FC4FF, 0.85));
    SKSpriteNode *bg = [SKSpriteNode spriteNodeWithTexture:tex size:pillSize];
    bg.zPosition = 0;
    bg.name = @"mouseBg";

    CGFloat mw = round(fontSize * 0.86);
    CGFloat mh = round(fontSize * 1.30);
    SKSpriteNode *glyph = BBSpriteFromBlock(CGSizeMake(ceil(mw) + 8.0, ceil(mh) + 8.0), ^(CGContextRef ctx, CGSize s) {
        CGPoint c = CGPointMake(round(s.width / 2.0), round(s.height / 2.0));
        CGRect body = CGRectMake(c.x - mw / 2.0, c.y - mh / 2.0, mw, mh);
        CGPathRef p = CGPathCreateWithRoundedRect(body, mw / 2.0, mw / 2.0, NULL);
        // body
        CGContextAddPath(ctx, p);
        CGContextSetFillColorWithColor(ctx, BBHex(0x0F1A3E, 0.94).CGColor);
        CGContextFillPath(ctx);
        // lit left button (top-left quadrant in y-up drawing)
        CGContextSaveGState(ctx);
        CGContextAddPath(ctx, p);
        CGContextClip(ctx);
        CGContextSetFillColorWithColor(ctx, BBHex(0xFFD66B, 0.98).CGColor);
        CGContextFillRect(ctx, CGRectMake(body.origin.x - 1.0, c.y, mw / 2.0 + 1.0, mh / 2.0 + 1.0));
        CGContextRestoreGState(ctx);
        // outline
        CGContextAddPath(ctx, p);
        CGContextSetStrokeColorWithColor(ctx, BBHex(0xF4F8FF, 0.95).CGColor);
        CGContextSetLineWidth(ctx, 1.6);
        CGContextStrokePath(ctx);
        // button split lines
        CGContextSetStrokeColorWithColor(ctx, BBHex(0xF4F8FF, 0.92).CGColor);
        CGContextSetLineWidth(ctx, 1.2);
        CGContextMoveToPoint(ctx, c.x, body.origin.y + mh);
        CGContextAddLineToPoint(ctx, c.x, c.y);
        CGContextMoveToPoint(ctx, body.origin.x, c.y);
        CGContextAddLineToPoint(ctx, body.origin.x + mw, c.y);
        CGContextStrokePath(ctx);
        // scroll wheel straddling the split
        CGRect wheel = CGRectMake(c.x - mw * 0.13, c.y + mh * 0.10, mw * 0.26, mh * 0.28);
        CGPathRef wp = CGPathCreateWithRoundedRect(wheel, mw * 0.13, mw * 0.13, NULL);
        CGContextAddPath(ctx, wp);
        CGContextSetFillColorWithColor(ctx, BBHex(0x0F1A3E, 0.96).CGColor);
        CGContextFillPath(ctx);
        CGContextAddPath(ctx, wp);
        CGContextSetStrokeColorWithColor(ctx, BBHex(0xF4F8FF, 0.95).CGColor);
        CGContextSetLineWidth(ctx, 1.2);
        CGContextStrokePath(ctx);
        CGPathRelease(wp);
        CGPathRelease(p);
    });
    glyph.position = CGPointMake(0.5, -0.5);
    glyph.zPosition = 1;
    glyph.name = @"mouseGlyph";

    SKNode *node = [SKNode node];
    [node addChild:bg];
    [node addChild:glyph];
    return node;
}

CGFloat BBLayoutControlHints(SKNode *parent, NSArray<NSDictionary<NSString *, id> *> *hints,
                             CGFloat centerX, CGFloat y, CGFloat keyFont, CGFloat labelFont,
                             CGFloat zPosition) {
    const CGFloat kTokenGap = 5.0;
    const CGFloat kCaptionGap = 7.0;
    const CGFloat kGroupGap = 26.0;
    NSMutableArray<NSNumber *> *groupWidths = [NSMutableArray array];
    CGFloat total = 0;
    for (NSDictionary<NSString *, id> *hint in hints) {
        NSArray<NSString *> *keys = hint[@"keys"] ?: @[];
        BOOL mouse = [hint[@"mouse"] boolValue];
        BOOL hasCaption = [hint[@"label"] length] > 0;
        CGFloat w = 0;
        NSInteger tokens = 0;
        for (NSString *k in keys) {
            w += ceil(BBMeasureText(k, BB_FONT_DEMI, keyFont).width + keyFont * 1.5);
            tokens++;
        }
        if (mouse) {
            w += ceil(keyFont * 2.4);
            tokens++;
        }
        if (tokens > 1) w += kTokenGap * (tokens - 1);
        if (hasCaption) {
            if (tokens > 0) w += kCaptionGap;
            w += BBMeasureText(hint[@"label"], BB_FONT_DEMI, labelFont).width + 1.5;
        }
        [groupWidths addObject:@(w)];
        total += w;
    }
    if (hints.count > 1) total += kGroupGap * (hints.count - 1);

    CGFloat cursor = centerX - total / 2.0;
    for (NSInteger i = 0; i < (NSInteger)hints.count; i++) {
        NSDictionary<NSString *, id> *hint = hints[i];
        NSString *name = hint[@"name"] ?: [NSString stringWithFormat:@"hint%ld", (long)i];
        NSArray<NSString *> *keys = hint[@"keys"] ?: @[];
        BOOL hasTokens = NO;
        for (NSInteger k = 0; k < (NSInteger)keys.count; k++) {
            CGFloat kw = ceil(BBMeasureText(keys[k], BB_FONT_DEMI, keyFont).width + keyFont * 1.5);
            SKNode *key = BBKeycapNode(keys[k], keyFont);
            key.name = [NSString stringWithFormat:@"%@_key%ld", name, (long)k];
            key.position = CGPointMake(cursor + kw / 2.0, y);
            key.zPosition = zPosition;
            [parent addChild:key];
            cursor += kw + kTokenGap;
            hasTokens = YES;
        }
        if ([hint[@"mouse"] boolValue]) {
            CGFloat mw = ceil(keyFont * 2.4);
            SKNode *mouse = BBMouseIconNode(keyFont);
            mouse.name = [NSString stringWithFormat:@"%@_mouse", name];
            mouse.position = CGPointMake(cursor + mw / 2.0, y);
            mouse.zPosition = zPosition;
            [parent addChild:mouse];
            cursor += mw + kTokenGap;
            hasTokens = YES;
        }
        NSString *caption = hint[@"label"];
        if (caption.length > 0) {
            if (hasTokens) cursor += (kCaptionGap - kTokenGap);
            SKLabelNode *label = BBMakeLabel(BB_FONT_DEMI, labelFont, BBHex(0x8FA7D8, 1.0));
            label.horizontalAlignmentMode = SKLabelHorizontalAlignmentModeLeft;
            label.text = caption;
            label.position = CGPointMake(cursor, y);
            label.zPosition = zPosition;
            label.name = [NSString stringWithFormat:@"%@_caption", name];
            [parent addChild:label];
            cursor += BBMeasureText(caption, BB_FONT_DEMI, labelFont).width + 1.5;
        }
        cursor += kGroupGap;
    }
    return total;
}

#pragma mark - Space background

SKNode *BBMakeSpaceBackground(CGSize size, BOOL lively, uint32_t seed) {
    SKNode *root = [SKNode node];
    root.name = @"spaceBackground";
    CGFloat w = size.width, h = size.height;

    // ---- static painted backdrop (gradient + nebulae + stars + bokeh)
    uint32_t rng = seed ^ 0x5EED1234u;
    SKTexture *baseTex = BBTextureFromBlock(size, ^(CGContextRef ctx, CGSize sz) {
        uint32_t rs = rng;
        CGPathRef full = CGPathCreateWithRect(CGRectMake(0, 0, w, h), NULL);
        BBFillLinearGradient(ctx, full,
                             @[BBHex(0x05081A, 1), BBHex(0x0A0E30, 1), BBHex(0x13134A, 1), BBHex(0x1D1560, 1)],
                             NULL, CGPointMake(0, 0), CGPointMake(0, h));
        CGPathRelease(full);

        // nebula clouds
        BBDrawGlow(ctx, CGPointMake(w * 0.80, h * 0.82), w * 0.56, BBHex(0x8A4DFF, 0.40));
        BBDrawGlow(ctx, CGPointMake(w * 0.16, h * 0.34), w * 0.52, BBHex(0x2AA8FF, 0.28));
        BBDrawGlow(ctx, CGPointMake(w * 0.92, h * 0.26), w * 0.42, BBHex(0xFF4FA8, 0.20));
        BBDrawGlow(ctx, CGPointMake(w * 0.42, h * 0.60), w * 0.40, BBHex(0x3E63FF, 0.15));
        // glowing horizon at the foot of the screen
        BBDrawGlow(ctx, CGPointMake(w * 0.5, -h * 0.10), w * 0.62, BBHex(0x4C8DFF, 0.30));

        // static stars
        for (int i = 0; i < 140; i++) {
            CGFloat x = BBRandomFloat(&rs) * w;
            CGFloat y = BBRandomFloat(&rs) * h;
            CGFloat r = 0.5 + pow(BBRandomFloat(&rs), 2.4) * 1.9;
            CGFloat a = 0.20 + BBRandomFloat(&rs) * 0.62;
            uint32_t pick = BBNextRandom(&rs) % 10u;
            NSColor *tint = (pick == 0) ? BBHex(0x9CD4FF, a) : (pick == 1 ? BBHex(0xFFE2A8, a) : BBHex(0xFFFFFF, a));
            CGContextSetFillColorWithColor(ctx, [tint CGColor]);
            CGContextFillEllipseInRect(ctx, CGRectMake(x - r, y - r, r * 2.0, r * 2.0));
        }
        // a few sparkle stars
        for (int i = 0; i < 10; i++) {
            CGFloat x = 30 + BBRandomFloat(&rs) * (w - 60);
            CGFloat y = h * 0.22 + BBRandomFloat(&rs) * h * 0.72;
            CGFloat sp = 4.5 + BBRandomFloat(&rs) * 7.0;
            BBDrawSparkle(ctx, CGPointMake(x, y), sp, BBHex(0xFFFFFF, 0.50 + BBRandomFloat(&rs) * 0.42));
        }
        // bokeh soap rings
        if (lively) {
            for (int i = 0; i < 9; i++) {
                CGFloat x = BBRandomFloat(&rs) * w;
                CGFloat y = BBRandomFloat(&rs) * h;
                CGFloat r = 14 + BBRandomFloat(&rs) * 46;
                NSColor *tint = (i % 3 == 0) ? BBHex(0x8FD4FF, 1) : (i % 3 == 1 ? BBHex(0xFF9AD0, 1) : BBHex(0xB9A2FF, 1));
                BBDrawGlow(ctx, CGPointMake(x, y), r * 1.25, BBAlpha(tint, 0.10));
                CGContextAddEllipseInRect(ctx, CGRectMake(x - r, y - r, r * 2.0, r * 2.0));
                CGContextSetStrokeColorWithColor(ctx, BBAlpha(tint, 0.17).CGColor);
                CGContextSetLineWidth(ctx, 1.5);
                CGContextStrokePath(ctx);
                CGContextSetFillColorWithColor(ctx, BBHex(0xFFFFFF, 0.16).CGColor);
                CGContextFillEllipseInRect(ctx, CGRectMake(x - r * 0.52, y + r * 0.34, r * 0.36, r * 0.22));
            }
        }
    });
    SKSpriteNode *base = [SKSpriteNode spriteNodeWithTexture:baseTex size:size];
    base.position = CGPointMake(w / 2.0, h / 2.0);
    base.zPosition = 0;
    [root addChild:base];

    // ---- twinkling stars
    CGFloat minY = lively ? 60.0 : 120.0;
    for (int i = 0; i < 24; i++) {
        CGFloat r = 0.9 + BBRandomFloat(&rng) * 1.6;
        SKShapeNode *star = [SKShapeNode shapeNodeWithCircleOfRadius:r];
        star.fillColor = BBHex(0xFFFFFF, 1.0);
        star.strokeColor = [NSColor clearColor];
        star.position = CGPointMake(16 + BBRandomFloat(&rng) * (w - 32),
                                    minY + BBRandomFloat(&rng) * (h - minY - 16));
        star.alpha = 0.15 + BBRandomFloat(&rng) * 0.35;
        star.zPosition = 1;
        CGFloat dur = 0.9 + BBRandomFloat(&rng) * 1.7;
        [star runAction:[SKAction repeatActionForever:[SKAction sequence:@[
            [SKAction fadeAlphaTo:0.95 duration:dur],
            [SKAction fadeAlphaTo:0.12 duration:dur],
        ]]]];
        [root addChild:star];
    }

    // ---- drifting translucent bubbles (menu scenes)
    if (lively) {
        SKTexture *bubbleTex = BBTextureFromBlock(CGSizeMake(96, 96), ^(CGContextRef ctx, CGSize s) {
            CGPathRef circ = CGPathCreateWithEllipseInRect(CGRectMake(8, 8, 80, 80), NULL);
            BBFillLinearGradient(ctx, circ,
                                 @[BBHex(0xFFFFFF, 0.34), BBHex(0xFFFFFF, 0.05), BBHex(0xFFFFFF, 0.20)],
                                 NULL, CGPointMake(48, 88), CGPointMake(48, 8));
            CGContextAddPath(ctx, circ);
            CGContextSetStrokeColorWithColor(ctx, BBHex(0xFFFFFF, 0.60).CGColor);
            CGContextSetLineWidth(ctx, 2.5);
            CGContextStrokePath(ctx);
            CGContextSaveGState(ctx);
            CGContextTranslateCTM(ctx, 32, 62);
            CGContextRotateCTM(ctx, -0.62);
            CGContextSetFillColorWithColor(ctx, BBHex(0xFFFFFF, 0.78).CGColor);
            CGContextFillEllipseInRect(ctx, CGRectMake(-17, -6, 34, 12));
            CGContextRestoreGState(ctx);
            CGContextSetFillColorWithColor(ctx, BBHex(0xFFFFFF, 0.88).CGColor);
            CGContextFillEllipseInRect(ctx, CGRectMake(54, 66, 9, 9));
            CGPathRelease(circ);
        });
        NSArray<NSColor *> *tints = @[
            BBHex(0x7FD8FF, 1), BBHex(0xFF8FCB, 1), BBHex(0xB79CFF, 1),
            BBHex(0xFFD27A, 1), BBHex(0x7FF0C8, 1),
        ];
        for (int i = 0; i < 13; i++) {
            SKSpriteNode *b = [SKSpriteNode spriteNodeWithTexture:bubbleTex size:CGSizeMake(96, 96)];
            CGFloat scale = 0.42 + BBRandomFloat(&rng) * 0.85;
            b.xScale = scale;
            b.yScale = scale;
            b.color = tints[i % tints.count];
            b.colorBlendFactor = 0.8;
            b.alpha = 0.45 + BBRandomFloat(&rng) * 0.35;
            b.zPosition = 2;
            b.zRotation = BBRandomFloat(&rng) * M_PI * 2.0;
            CGFloat x = 40 + BBRandomFloat(&rng) * (w - 80);
            CGFloat startY = -40 + BBRandomFloat(&rng) * (h + 220);
            CGFloat topY = h + 220;
            CGFloat span = (h + 220) - (-40);
            CGFloat travel = topY - startY;
            CGFloat dur = 15.0 + BBRandomFloat(&rng) * 16.0;
            b.position = CGPointMake(x, startY);
            // first partial pass from the random start, then loop from below the screen to above it
            SKAction *first = [SKAction moveByX:0 y:travel duration:MAX(0.4, dur * travel / span)];
            SKAction *snapDown = [SKAction moveByX:0 y:-span duration:0];
            SKAction *loop = [SKAction repeatActionForever:[SKAction sequence:@[
                [SKAction moveByX:0 y:span duration:dur],
                [SKAction moveByX:0 y:-span duration:0],
            ]]];
            [b runAction:[SKAction sequence:@[first, snapDown, loop]]];
            [b runAction:[SKAction repeatActionForever:[SKAction rotateByAngle:M_PI * 2.0 duration:34.0 + BBRandomFloat(&rng) * 20.0]]];
            [root addChild:b];
        }
    }

    return root;
}

