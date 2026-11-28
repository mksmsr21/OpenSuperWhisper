// Renders the app icon (AppIcon.icns) and the menu bar template (tray_icon.pdf).
// Usage: swift Scripts/make_icons.swift <output-dir>
// Geometry follows the 160x160 design: black tile, four level bars rising
// into a text cursor, two short text lines.
import AppKit

struct Shape {
    let x, y, width, height: CGFloat
    var opacity: CGFloat = 1
}

let bars = [
    Shape(x: 24, y: 72, width: 9, height: 16, opacity: 0.45),
    Shape(x: 40, y: 62, width: 9, height: 36, opacity: 0.6),
    Shape(x: 56, y: 48, width: 9, height: 64, opacity: 0.75),
    Shape(x: 72, y: 58, width: 9, height: 44, opacity: 0.9),
]
let cursor = Shape(x: 96, y: 32, width: 7, height: 96)
let textLines = [
    Shape(x: 110, y: 74, width: 28, height: 7),
    Shape(x: 110, y: 88, width: 18, height: 7),
]

/// Draws a design-space shape (top-left origin, 160 units) into a flipped-free CG context.
func fill(_ shape: Shape, in context: CGContext, origin: CGPoint, unit: CGFloat, canvasHeight: CGFloat, opacity: CGFloat) {
    let rect = CGRect(
        x: origin.x + shape.x * unit,
        y: canvasHeight - origin.y - (shape.y + shape.height) * unit,
        width: shape.width * unit,
        height: shape.height * unit
    )
    let radius = min(rect.width, rect.height) / 2
    context.setFillColor(NSColor.white.withAlphaComponent(opacity).cgColor)
    context.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
    context.fillPath()
}

/// Apple's macOS icon grid: 824 px tile with ~185 px corners centred in a 1024 px canvas.
func appIcon(pixels: Int) -> Data {
    let size = CGFloat(pixels)
    let scale = size / 1024
    let context = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    let tile = CGRect(x: 100 * scale, y: 100 * scale, width: 824 * scale, height: 824 * scale)
    let tilePath = CGPath(roundedRect: tile, cornerWidth: 185.4 * scale, cornerHeight: 185.4 * scale, transform: nil)

    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -10 * scale), blur: 24 * scale,
                      color: NSColor.black.withAlphaComponent(0.3).cgColor)
    context.setFillColor(NSColor(white: 0.067, alpha: 1).cgColor)
    context.addPath(tilePath)
    context.fillPath()
    context.restoreGState()

    // Below 64 px the translucent bars blur into the tile, so they are drawn opaque.
    let small = pixels < 64
    let unit = 824 * scale / 160
    let origin = CGPoint(x: tile.minX, y: tile.minY)
    for shape in bars + [cursor] + textLines {
        fill(shape, in: context, origin: origin, unit: unit, canvasHeight: size,
             opacity: small ? 1 : shape.opacity)
    }

    let rep = NSBitmapImageRep(cgImage: context.makeImage()!)
    return rep.representation(using: .png, properties: [:])!
}

/// Menu bar template: bars and cursor only, opaque black, 18 pt square.
func trayTemplatePDF() -> Data {
    let side: CGFloat = 18
    let glyph = bars + [cursor]
    let minX = glyph.map(\.x).min()!, maxX = glyph.map { $0.x + $0.width }.max()!
    let minY = glyph.map(\.y).min()!, maxY = glyph.map { $0.y + $0.height }.max()!
    let unit = 16 / (maxY - minY)
    let origin = CGPoint(
        x: (side - (maxX - minX) * unit) / 2 - minX * unit,
        y: 1 - minY * unit
    )

    let data = NSMutableData()
    var box = CGRect(x: 0, y: 0, width: side, height: side)
    let consumer = CGDataConsumer(data: data as CFMutableData)!
    let context = CGContext(consumer: consumer, mediaBox: &box, nil)!
    context.beginPDFPage(nil)
    for shape in glyph {
        let rect = CGRect(
            x: origin.x + shape.x * unit,
            y: side - origin.y - (shape.y + shape.height) * unit,
            width: shape.width * unit,
            height: shape.height * unit
        )
        let radius = min(rect.width, rect.height) / 2
        context.setFillColor(NSColor.black.cgColor)
        context.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
        context.fillPath()
    }
    context.endPDFPage()
    context.closePDF()
    return data as Data
}

let output = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? ".")
let iconset = output.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    try appIcon(pixels: points).write(to: iconset.appendingPathComponent("icon_\(points)x\(points).png"))
    try appIcon(pixels: points * 2).write(to: iconset.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
}
try trayTemplatePDF().write(to: output.appendingPathComponent("tray_icon.pdf"))
print("Wrote \(iconset.path) and tray_icon.pdf")
