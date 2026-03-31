#import "BBShapes.h"
#import "BBCommon.h"

static CGPathRef BBCreateHeartPath(CGFloat r) {
    CGMutablePathRef p = CGPathCreateMutable();
    CGPathMoveToPoint(p, NULL, 0, -r);
    CGPathAddCurveToPoint(p, NULL, -r * 1.25, r * 0.25, -r * 0.75, r * 1.15, 0, r * 0.45);
    CGPathAddCurveToPoint(p, NULL, r * 0.75, r * 1.15, r * 1.25, r * 0.25, 0, -r);
    CGPathCloseSubpath(p);
    return p;
}

CGPathRef BBCreateShapePath(NSInteger shape, CGFloat radius, uint32_t seed) {
    if (radius <= 0) radius = 1;

    switch (shape) {
        case BBShapeCircle: {
            CGMutablePathRef p = CGPathCreateMutable();
            CGPathAddEllipseInRect(p, NULL, CGRectMake(-radius, -radius, radius * 2, radius * 2));
            return p;
        }
        case BBShapeHexagon: {
            CGMutablePathRef p = CGPathCreateMutable();
            for (int i = 0; i < 6; i++) {
                CGFloat a = (CGFloat)(M_PI / 3.0 * i - M_PI / 6.0);
                CGFloat x = cos(a) * radius;
                CGFloat y = sin(a) * radius;
                if (i == 0) CGPathMoveToPoint(p, NULL, x, y);
                else CGPathAddLineToPoint(p, NULL, x, y);
            }
            CGPathCloseSubpath(p);
            return p;
        }
        case BBShapeStar: {
            CGMutablePathRef p = CGPathCreateMutable();
            for (int i = 0; i < 10; i++) {
                CGFloat a = (CGFloat)(M_PI / 5.0 * i - M_PI / 2.0);
                CGFloat rr = (i % 2 == 0) ? radius : radius * 0.46;
                CGFloat x = cos(a) * rr;
                CGFloat y = sin(a) * rr;
                if (i == 0) CGPathMoveToPoint(p, NULL, x, y);
                else CGPathAddLineToPoint(p, NULL, x, y);
            }
            CGPathCloseSubpath(p);
            return p;
        }
        case BBShapeDiamond: {
            CGMutablePathRef p = CGPathCreateMutable();
            CGPathMoveToPoint(p, NULL, 0, radius);
            CGPathAddLineToPoint(p, NULL, radius * 0.78, 0);
            CGPathAddLineToPoint(p, NULL, 0, -radius);
            CGPathAddLineToPoint(p, NULL, -radius * 0.78, 0);
            CGPathCloseSubpath(p);
            return p;
        }
        case BBShapeHeart:
            return BBCreateHeartPath(radius);
        case BBShapeBlob:
        default: {
            CGMutablePathRef p = CGPathCreateMutable();
            NSInteger points = 14;
            for (NSInteger i = 0; i < points; i++) {
                CGFloat a = (CGFloat)(2.0 * M_PI * i / points);
                CGFloat jitter = 0.78 + 0.24 * BBRandomFloat(&seed);
                CGFloat x = cos(a) * radius * jitter;
                CGFloat y = sin(a) * radius * jitter;
                if (i == 0) CGPathMoveToPoint(p, NULL, x, y);
                else CGPathAddLineToPoint(p, NULL, x, y);
            }
            CGPathCloseSubpath(p);
            return p;
        }
    }
}
