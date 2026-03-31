// Bubble Break app icon generator.
// Usage: xcrun swift tools/make_icon.swift <output-1024.png>
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let size: CGFloat = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: space, components: [r, g, b, a])!
}
func rounded(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}
func circle(_ center: CGPoint, _ radius: CGFloat) -> CGPath {
    CGPath(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2), transform: nil)
}
func radialFill(_ c: CGContext, _ center: CGPoint, _ radius: CGFloat, _ colors: [CGColor], _ locs: [CGFloat]) {
    guard let g = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: locs) else { return }
    c.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
}
func strokeLine(_ c: CGContext, _ a: CGPoint, _ b: CGPoint, _ color: CGColor, _ width: CGFloat) {
    c.saveGState()
    c.setLineCap(.round)
    c.setLineJoin(.round)
    c.setStrokeColor(color)
    c.setLineWidth(width)
    c.move(to: a)
    c.addLine(to: b)
    c.strokePath()
    c.restoreGState()
}
func drawBubble(_ c: CGContext, _ center: CGPoint, _ r: CGFloat, _ light: CGColor, _ mid: CGColor,
                _ dark: CGColor, _ rim: CGColor, _ hl: CGFloat) {
    // soft halo
    radialFill(c, center, r * 1.45, [mid.copy(alpha: 0.30)!, mid.copy(alpha: 0)!], [0, 1])
    let path = circle(center, r)
    c.saveGState()
    c.addPath(path)
    c.clip()
    c.setFillColor(dark)
    c.fill(CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
    let hlCenter = CGPoint(x: center.x - r * 0.30, y: center.y + r * 0.32)
    radialFill(c, hlCenter, r * 1.6, [light, mid.copy(alpha: 0.96)!, dark], [0, 0.40, 1])
    // bottom shading
    radialFill(c, CGPoint(x: center.x + r * 0.35, y: center.y - r * 0.75), r * 1.1,
               [dark.copy(alpha: 0.0)!, dark.copy(alpha: 0.55)!], [0, 1])
    c.restoreGState()
    c.addPath(path)
    c.setStrokeColor(rim)
    c.setLineWidth(max(5, r * 0.055))
    c.strokePath()
    // gloss streak
    c.saveGState()
    c.translateBy(x: center.x - r * 0.30, y: center.y + r * 0.42)
    c.rotate(by: -0.52)
    c.setFillColor(rgb(1, 1, 1, hl))
    c.fillEllipse(in: CGRect(x: -r * 0.40, y: -r * 0.15, width: r * 0.80, height: r * 0.30))
    c.restoreGState()
    // small specular dot
    c.setFillColor(rgb(1, 1, 1, min(1, hl + 0.15)))
    let dr = r * 0.07
    c.fillEllipse(in: CGRect(x: center.x + r * 0.14 - dr, y: center.y + r * 0.58 - dr, width: dr * 2, height: dr * 2))
}
func drawSparkle(_ c: CGContext, _ p: CGPoint, _ s: CGFloat, _ color: CGColor) {
    c.saveGState()
    c.setFillColor(color)
    let path = CGMutablePath()
    path.move(to: CGPoint(x: p.x, y: p.y + s))
    path.addQuadCurve(to: CGPoint(x: p.x + s, y: p.y), control: CGPoint(x: p.x + s * 0.18, y: p.y + s * 0.18))
    path.addQuadCurve(to: CGPoint(x: p.x, y: p.y - s), control: CGPoint(x: p.x + s * 0.18, y: p.y - s * 0.18))
    path.addQuadCurve(to: CGPoint(x: p.x - s, y: p.y), control: CGPoint(x: p.x - s * 0.18, y: p.y - s * 0.18))
    path.addQuadCurve(to: CGPoint(x: p.x, y: p.y + s), control: CGPoint(x: p.x - s * 0.18, y: p.y + s * 0.18))
    path.closeSubpath()
    c.addPath(path)
    c.fillPath()
    c.restoreGState()
}

let iconRect = CGRect(x: 92, y: 92, width: 840, height: 840)
let iconPath = rounded(iconRect, 190)

// drop shadow + base
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -16), blur: 30, color: rgb(0, 0, 0, 0.55))
ctx.addPath(iconPath)
ctx.setFillColor(rgb(0.05, 0.07, 0.20))
ctx.fillPath()
ctx.restoreGState()

// clip to icon tile
ctx.saveGState()
ctx.addPath(iconPath)
ctx.clip()

// background gradient
if let g = CGGradient(colorsSpace: space,
                      colors: [rgb(0.03, 0.04, 0.15), rgb(0.07, 0.09, 0.36), rgb(0.10, 0.22, 0.68)] as CFArray,
                      locations: [0, 0.5, 1]) {
    ctx.drawLinearGradient(g, start: CGPoint(x: 512, y: 92), end: CGPoint(x: 512, y: 932), options: [])
}
// nebula glows
radialFill(ctx, CGPoint(x: 800, y: 850), 520, [rgb(0.62, 0.36, 1.0, 0.55), rgb(0.62, 0.36, 1.0, 0)], [0, 1])
radialFill(ctx, CGPoint(x: 190, y: 300), 480, [rgb(0.16, 0.75, 1.0, 0.38), rgb(0.16, 0.75, 1.0, 0)], [0, 1])
radialFill(ctx, CGPoint(x: 830, y: 230), 340, [rgb(1.0, 0.35, 0.70, 0.26), rgb(1.0, 0.35, 0.70, 0)], [0, 1])

// stars
var seed: UInt32 = 20261217
func rand() -> CGFloat {
    seed = seed &* 1664525 &+ 1013904223
    return CGFloat(seed >> 8) / CGFloat(1 << 24)
}
for _ in 0..<60 {
    let x = 110 + rand() * 804
    let y = 110 + rand() * 804
    let r = 1.2 + pow(rand(), 2.2) * 3.4
    ctx.setFillColor(rgb(1, 1, 1, 0.25 + rand() * 0.6))
    ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
}

// background bubbles
drawBubble(ctx, CGPoint(x: 775, y: 625), 44, rgb(0.92, 1, 1), rgb(0.34, 0.85, 1.0), rgb(0.11, 0.50, 0.85), rgb(0.05, 0.24, 0.50), 0.7)
drawBubble(ctx, CGPoint(x: 258, y: 305), 84, rgb(1, 0.985, 0.88), rgb(1.0, 0.83, 0.29), rgb(0.89, 0.54, 0.06), rgb(0.49, 0.27, 0.02), 0.75)
drawBubble(ctx, CGPoint(x: 705, y: 348), 112, rgb(1.0, 0.90, 0.96), rgb(1.0, 0.48, 0.80), rgb(0.82, 0.18, 0.59), rgb(0.45, 0.07, 0.34), 0.75)

// wire (harpoon) glow + shaft
strokeLine(ctx, CGPoint(x: 455, y: 118), CGPoint(x: 455, y: 300), rgb(1.0, 0.83, 0.3, 0.35), 56)
strokeLine(ctx, CGPoint(x: 455, y: 118), CGPoint(x: 455, y: 300), rgb(0.42, 0.24, 0.0), 34)
strokeLine(ctx, CGPoint(x: 455, y: 118), CGPoint(x: 455, y: 300), rgb(1.0, 0.85, 0.32), 22)
strokeLine(ctx, CGPoint(x: 455, y: 118), CGPoint(x: 455, y: 300), rgb(1.0, 0.97, 0.82), 8)

// main bubble
drawBubble(ctx, CGPoint(x: 455, y: 522), 232, rgb(0.91, 0.98, 1.0), rgb(0.25, 0.66, 1.0), rgb(0.10, 0.21, 0.72), rgb(0.05, 0.12, 0.40), 0.8)

// fork prongs hooking the bubble
for (ax, ay) in [(384.0, 372.0), (526.0, 372.0)] {
    strokeLine(ctx, CGPoint(x: 455, y: 300), CGPoint(x: ax, y: ay), rgb(0.42, 0.24, 0.0), 38)
    strokeLine(ctx, CGPoint(x: 455, y: 300), CGPoint(x: ax, y: ay), rgb(1.0, 0.85, 0.32), 25)
    strokeLine(ctx, CGPoint(x: 455, y: 300), CGPoint(x: ax, y: ay), rgb(1.0, 0.97, 0.82), 9)
}

// sparkles
drawSparkle(ctx, CGPoint(x: 730, y: 660), 30, rgb(1, 0.95, 0.75, 0.95))
drawSparkle(ctx, CGPoint(x: 300, y: 700), 20, rgb(1, 1, 1, 0.85))
drawSparkle(ctx, CGPoint(x: 800, y: 500), 15, rgb(1, 1, 1, 0.75))
drawSparkle(ctx, CGPoint(x: 165, y: 560), 13, rgb(0.75, 0.93, 1.0, 0.8))
drawSparkle(ctx, CGPoint(x: 610, y: 792), 18, rgb(1, 0.95, 0.75, 0.85))

// bottom inner shade
if let g = CGGradient(colorsSpace: space, colors: [rgb(0, 0, 0, 0.34), rgb(0, 0, 0, 0)] as CFArray, locations: [0, 1]) {
    ctx.drawLinearGradient(g, start: CGPoint(x: 512, y: 92), end: CGPoint(x: 512, y: 300), options: [])
}
ctx.restoreGState()

// inner highlight border
ctx.addPath(rounded(CGRect(x: 104, y: 104, width: 816, height: 816), 178))
ctx.setStrokeColor(rgb(1, 1, 1, 0.20))
ctx.setLineWidth(6)
ctx.strokePath()

// save
let outPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon_1024.png"
let image = ctx.makeImage()!
let url = URL(fileURLWithPath: outPath) as CFURL
let dest = CGImageDestinationCreateWithURL(url, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, image, nil)
if !CGImageDestinationFinalize(dest) {
    fputs("Failed to write icon\n", stderr)
    exit(1)
}
print("Wrote \(outPath)")
