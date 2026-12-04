// Draws Huddle's app icon. Run: swift Tools/make-icon.swift  (writes Resources/AppIcon.icns and docs/images/icon.png)
import AppKit

func render(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(px), k = s / 1024
    func c(_ r: Int, _ g: Int, _ b: Int, _ a: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: a)
    }
    // Body on Apple's grid: 824pt square, centred, with a soft shadow.
    let body = NSRect(x: 100 * k, y: 100 * k, width: 824 * k, height: 824 * k)
    let shape = NSBezierPath(roundedRect: body, xRadius: 185 * k, yRadius: 185 * k)
    NSGraphicsContext.saveGraphicsState()
    let sh = NSShadow(); sh.shadowColor = c(0, 0, 0, 0.28); sh.shadowBlurRadius = 24 * k; sh.shadowOffset = NSSize(width: 0, height: -10 * k)
    sh.set()
    c(40, 110, 240).setFill(); shape.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(colors: [c(98, 176, 255), c(52, 128, 250), c(30, 88, 222)], atLocations: [0, 0.55, 1], colorSpace: .sRGB)!
        .draw(in: shape, angle: -90)
    // Glass highlight on the top half.
    NSGraphicsContext.saveGraphicsState()
    shape.addClip()
    NSGradient(starting: c(255, 255, 255, 0.28), ending: c(255, 255, 255, 0))!
        .draw(in: NSRect(x: body.minX, y: body.midY, width: body.width, height: body.height / 2), angle: -90)
    NSGraphicsContext.restoreGraphicsState()
    let edge = NSBezierPath(roundedRect: body.insetBy(dx: 3 * k, dy: 3 * k), xRadius: 182 * k, yRadius: 182 * k)
    edge.lineWidth = 4 * k; c(255, 255, 255, 0.35).setStroke(); edge.stroke()

    // Four tiles huddled together.
    let tile: CGFloat = 250 * k, gap: CGFloat = 44 * k
    let start = NSPoint(x: body.midX - tile - gap / 2, y: body.midY - tile - gap / 2)
    for i in 0..<4 {
        let col = CGFloat(i % 2), row = CGFloat(1 - i / 2)
        let r = NSRect(x: start.x + col * (tile + gap), y: start.y + row * (tile + gap), width: tile, height: tile)
        let p = NSBezierPath(roundedRect: r, xRadius: 62 * k, yRadius: 62 * k)
        NSGraphicsContext.saveGraphicsState()
        let ts = NSShadow(); ts.shadowColor = c(0, 30, 90, 0.35); ts.shadowBlurRadius = 18 * k; ts.shadowOffset = NSSize(width: 0, height: -8 * k)
        ts.set()
        (i == 1 ? c(255, 159, 10) : c(255, 255, 255, 0.92)).setFill(); p.fill()
        NSGraphicsContext.restoreGraphicsState()
        let top = i == 1 ? c(255, 196, 90) : c(255, 255, 255, 1)
        let bottom = i == 1 ? c(255, 140, 0) : c(222, 234, 255, 1)
        NSGradient(starting: top, ending: bottom)!.draw(in: p, angle: -90)
    }
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let fm = FileManager.default
let set = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("HuddleIcon.iconset")
try? fm.removeItem(at: set)
try! fm.createDirectory(at: set, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    try! render(size).write(to: set.appendingPathComponent("icon_\(size)x\(size).png"))
    try! render(size * 2).write(to: set.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", set.path, "-o", "Resources/AppIcon.icns"]
try! p.run(); p.waitUntilExit()
try! render(1024).write(to: URL(fileURLWithPath: "docs/images/icon.png"))
print("icon written")
