import AppKit

let directory = CommandLine.arguments[1]
try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)

let sizes: [(String, Int)] = [
    ("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64),
    ("128x128", 128), ("128x128@2x", 256), ("256x256", 256), ("256x256@2x", 512),
    ("512x512", 512), ("512x512@2x", 1024),
]

func drawBody(side: CGFloat) {
    let inset = side * 0.1
    let body = NSRect(x: inset, y: inset, width: side - inset * 2, height: side - inset * 2)
    let shape = NSBezierPath(roundedRect: body, xRadius: body.width * 0.225, yRadius: body.width * 0.225)

    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowOffset = NSSize(width: 0, height: -side * 0.012)
    shadow.shadowBlurRadius = side * 0.03
    shadow.shadowColor = NSColor(white: 0, alpha: 0.3)
    shadow.set()
    NSColor.black.setFill()
    shape.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGradient(colors: [
        NSColor(red: 0.99, green: 0.62, blue: 0.22, alpha: 1),
        NSColor(red: 0.98, green: 0.78, blue: 0.27, alpha: 1),
        NSColor(red: 0.99, green: 0.90, blue: 0.55, alpha: 1),
    ])!.draw(in: shape, angle: 60)

    let rim = NSBezierPath(roundedRect: body.insetBy(dx: side * 0.004, dy: side * 0.004),
                           xRadius: body.width * 0.22, yRadius: body.width * 0.22)
    rim.lineWidth = side * 0.006
    NSColor(white: 1, alpha: 0.4).setStroke()
    rim.stroke()
}

func drawCard(side: CGFloat) {
    let rect = NSRect(x: side * 0.24, y: side * 0.22, width: side * 0.52, height: side * 0.56)
    let card = NSBezierPath(roundedRect: rect, xRadius: side * 0.09, yRadius: side * 0.09)

    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowOffset = NSSize(width: 0, height: -side * 0.014)
    shadow.shadowBlurRadius = side * 0.045
    shadow.shadowColor = NSColor(red: 0.45, green: 0.2, blue: 0, alpha: 0.35)
    shadow.set()
    NSColor(white: 1, alpha: 0.25).setFill()
    card.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGradient(colors: [NSColor(white: 1, alpha: 0.6), NSColor(white: 1, alpha: 0.25)])!.draw(in: card, angle: -90)
    let outline = NSBezierPath(cgPath: card.cgPath.copy(strokingWithWidth: side * 0.007, lineCap: .round, lineJoin: .round, miterLimit: 10))
    NSGradient(colors: [NSColor(white: 1, alpha: 0.95), NSColor(white: 1, alpha: 0.3)])!.draw(in: outline, angle: -60)

    let ink = NSColor(red: 0.55, green: 0.30, blue: 0.02, alpha: 0.85)
    for row in 0..<3 {
        let y = rect.maxY - side * (0.15 + CGFloat(row) * 0.13)
        let dot = NSBezierPath(ovalIn: NSRect(x: rect.minX + side * 0.07, y: y - side * 0.035, width: side * 0.07, height: side * 0.07))
        dot.lineWidth = side * 0.012
        ink.setStroke()
        dot.stroke()
        let line = NSBezierPath(roundedRect: NSRect(x: rect.minX + side * 0.18, y: y - side * 0.012,
                                                    width: side * (row == 2 ? 0.17 : 0.26), height: side * 0.024),
                                xRadius: side * 0.012, yRadius: side * 0.012)
        ink.setFill()
        line.fill()
    }
}

func render(_ pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: pixels, height: pixels)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let side = CGFloat(pixels)
    drawBody(side: side)
    drawCard(side: side)
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for (name, pixels) in sizes {
    try render(pixels).write(to: URL(fileURLWithPath: "\(directory)/icon_\(name).png"))
}
