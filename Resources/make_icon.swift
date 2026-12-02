// Renders the app icon PNGs into an .iconset folder: swift make_icon.swift <out.iconset>
// Dark tile, bulb whose glass glows warm amber, silver screw base, soft halo behind the glass.
import AppKit

let out = CommandLine.arguments[1]
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)

let entries: [(String, Int)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32), ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256), ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024),
]

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: a)
}

func bitmap(_ px: Int) -> NSBitmapImageRep {
    NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                     samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                     colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
}

func draw(into rep: NSBitmapImageRep, _ body: () -> Void) {
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    body()
    NSGraphicsContext.restoreGraphicsState()
}

for (name, px) in entries {
    let s = CGFloat(px)
    let tile = NSRect(x: 0, y: 0, width: s, height: s).insetBy(dx: s * 0.09, dy: s * 0.09)

    // Bulb symbol geometry
    let cfg = NSImage.SymbolConfiguration(pointSize: s * 0.46, weight: .semibold)
        .applying(NSImage.SymbolConfiguration(paletteColors: [.white]))
    let sym = NSImage(systemSymbolName: "lightbulb.fill", accessibilityDescription: nil)!.withSymbolConfiguration(cfg)!
    let sz = sym.size
    let bulbRect = NSRect(x: (s - sz.width) / 2, y: (s - sz.height) / 2 - s * 0.01, width: sz.width, height: sz.height)
    // The glass is roughly the top 64% of the symbol; below it are the base rings.
    let glassBottom = bulbRect.minY + bulbRect.height * 0.36
    let glassCenter = NSPoint(x: bulbRect.midX, y: bulbRect.minY + bulbRect.height * 0.68)

    // Layer 1: bulb, white silhouette, with glass recolored warm (sourceAtop keeps it inside the shape)
    let bulb = bitmap(px)
    draw(into: bulb) {
        sym.draw(in: bulbRect)
        NSGraphicsContext.current!.compositingOperation = .sourceAtop
        // base rings: soft silver
        NSGradient(starting: rgb(236, 236, 240), ending: rgb(170, 170, 180))!
            .draw(in: NSRect(x: 0, y: 0, width: s, height: glassBottom), angle: 90)
        // glass: hot white-yellow center fading to amber
        NSGraphicsContext.current!.saveGraphicsState()
        NSBezierPath(rect: NSRect(x: 0, y: glassBottom, width: s, height: s - glassBottom)).addClip()
        NSGradient(colors: [rgb(255, 251, 228), rgb(255, 214, 120), rgb(255, 160, 50)],
                   atLocations: [0, 0.55, 1], colorSpace: .sRGB)!
            .draw(fromCenter: NSPoint(x: glassCenter.x - s * 0.03, y: glassCenter.y + s * 0.04), radius: 0,
                  toCenter: glassCenter, radius: bulbRect.width * 0.62, options: [.drawsAfterEndingLocation])
        NSGraphicsContext.current!.restoreGraphicsState()
    }

    // Final composite
    let rep = bitmap(px)
    draw(into: rep) {
        let path = NSBezierPath(roundedRect: tile, xRadius: s * 0.19, yRadius: s * 0.19)
        NSGradient(starting: rgb(48, 46, 50), ending: rgb(18, 18, 22))!.draw(in: path, angle: -90)

        // warm halo behind the glass, clipped to the tile
        NSGraphicsContext.current!.saveGraphicsState()
        path.addClip()
        NSGradient(colors: [rgb(255, 190, 80, 0.55), rgb(255, 150, 40, 0.18), rgb(255, 140, 30, 0)],
                   atLocations: [0, 0.5, 1], colorSpace: .sRGB)!
            .draw(fromCenter: glassCenter, radius: 0, toCenter: glassCenter, radius: s * 0.36, options: [])
        NSGraphicsContext.current!.restoreGraphicsState()

        // glow that hugs the glass edge
        let shadow = NSShadow()
        shadow.shadowColor = rgb(255, 170, 60, 0.9)
        shadow.shadowBlurRadius = s * 0.06
        shadow.shadowOffset = .zero
        shadow.set()
        NSImage(cgImage: bulb.cgImage!, size: NSSize(width: s, height: s))
            .draw(in: NSRect(x: 0, y: 0, width: s, height: s))
    }
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/\(name).png"))
}
