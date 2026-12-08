// Draws the website's browser-tab icon: Huddle's four tiles without the blue app-icon body,
// so it sits quietly next to other sites' icons. The orange tile keeps it recognisable.
// Run: swift Tools/make-favicon.swift  (writes docs/favicon.svg and docs/images/favicon-32.png)
import AppKit

// Geometry on a 32-unit grid: 2x2 tiles, 13 units each, 2-unit gap, 2-unit margin.
let tiles: [(x: CGFloat, y: CGFloat, accent: Bool)] = [(2, 2, false), (17, 2, true), (2, 17, false), (17, 17, false)]
let size: CGFloat = 13, radius: CGFloat = 3.5
let accent = "#FF9F0A", light = "#48484A", dark = "#D1D1D6", fallback = "#8E8E93"

// SVG: tiles follow the visitor's light or dark appearance.
var svg = """
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32">
<style>.t{fill:\(light)}.a{fill:\(accent)}@media (prefers-color-scheme:dark){.t{fill:\(dark)}}</style>

"""
for t in tiles {
    svg += "<rect class=\"\(t.accent ? "a" : "t")\" x=\"\(Int(t.x))\" y=\"\(Int(t.y))\" width=\"\(Int(size))\" height=\"\(Int(size))\" rx=\"\(radius)\"/>\n"
}
svg += "</svg>\n"
try! svg.write(toFile: "docs/favicon.svg", atomically: true, encoding: .utf8)

// PNG fallback for browsers without SVG icons: a mid grey that reads on light and dark tab bars.
func hex(_ s: String) -> NSColor {
    let v = Int(s.dropFirst(), radix: 16)!
    return NSColor(srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
}
func png(_ px: Int, to path: String) {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let k = CGFloat(px) / 32
    for t in tiles {
        // SVG's y runs down; AppKit's runs up.
        let r = NSRect(x: t.x * k, y: (32 - t.y - size) * k, width: size * k, height: size * k)
        hex(t.accent ? accent : fallback).setFill()
        NSBezierPath(roundedRect: r, xRadius: radius * k, yRadius: radius * k).fill()
    }
    NSGraphicsContext.restoreGraphicsState()
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}
png(32, to: "docs/images/favicon-32.png")
print("favicon written")
