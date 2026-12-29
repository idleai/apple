import AppKit

let target = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for scale in 1...2 {
        let side = size * scale
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        let ctx = NSGraphicsContext.current!.cgContext
        ctx.scaleBy(x: CGFloat(side) / 1024, y: CGFloat(side) / 1024)
        let base = NSBezierPath(
            roundedRect: NSRect(x: 84, y: 84, width: 856, height: 856), xRadius: 193, yRadius: 193)
        NSGradient(
            starting: NSColor(srgbRed: 0.16, green: 0.21, blue: 0.33, alpha: 1),
            ending: NSColor(srgbRed: 0.025, green: 0.035, blue: 0.09, alpha: 1))!.draw(in: base, angle: -80)
        for dir: CGFloat in [1, -1] {
            for idx in -1...1 {
                let color = [NSColor.systemMint, .systemBlue, .systemPurple][idx + 1]
                let y = 512 + CGFloat(idx) * 165
                let p = NSBezierPath()
                p.move(to: NSPoint(x: 512, y: 512))
                p.curve(
                    to: NSPoint(x: 512 + dir * 260, y: y), controlPoint1: NSPoint(x: 512 + dir * 167, y: 512),
                    controlPoint2: NSPoint(x: 512 + dir * 152, y: y))
                p.lineWidth = 18
                color.setStroke()
                p.stroke()
                color.setFill()
                NSBezierPath(ovalIn: NSRect(x: 512 + dir * 268 - 30, y: y - 30, width: 60, height: 60)).fill()
            }
        }
        for (radius, color) in [(136.0, NSColor.systemCyan), (119.0, .black), (85.0, .systemBlue)] {
            color.setFill()
            NSBezierPath(ovalIn: NSRect(x: 512 - radius, y: 512 - radius, width: radius * 2, height: radius * 2))
                .fill()
        }
        NSGraphicsContext.restoreGraphicsState()
        let name = "icon_\(size)x\(size)" + (scale == 1 ? "" : "@2x") + ".png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: target.appendingPathComponent(name))
    }
}
