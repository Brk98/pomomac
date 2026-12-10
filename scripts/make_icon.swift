// Genera un .iconset con el icono de la app. Uso: swift scripts/make_icon.swift <carpeta.iconset>
import AppKit

let out = URL(fileURLWithPath: CommandLine.arguments[1])
try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

func render(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let s = CGFloat(px)
    let inset = s * 0.1
    let rect = NSRect(x: inset, y: inset, width: s - 2 * inset, height: s - 2 * inset)
    let bg = NSBezierPath(roundedRect: rect, xRadius: rect.width * 0.225, yRadius: rect.width * 0.225)
    NSGradient(starting: NSColor(calibratedWhite: 0.99, alpha: 1), ending: NSColor(calibratedWhite: 0.88, alpha: 1))!
        .draw(in: bg, angle: -90)

    let c = NSPoint(x: rect.midX, y: rect.midY)
    let r = rect.width * 0.30
    let lw = rect.width * 0.075

    let track = NSBezierPath()
    track.appendArc(withCenter: c, radius: r, startAngle: 0, endAngle: 360)
    track.lineWidth = lw
    NSColor(calibratedWhite: 0, alpha: 0.08).setStroke()
    track.stroke()

    let arc = NSBezierPath()
    arc.appendArc(withCenter: c, radius: r, startAngle: 90, endAngle: 90 - 270, clockwise: true)
    arc.lineWidth = lw
    arc.lineCapStyle = .round
    NSColor(calibratedRed: 0.93, green: 0.33, blue: 0.27, alpha: 1).setStroke()
    arc.stroke()

    let dotR = rect.width * 0.045
    NSColor(calibratedWhite: 0.15, alpha: 1).setFill()
    NSBezierPath(ovalIn: NSRect(x: c.x - dotR, y: c.y - dotR, width: dotR * 2, height: dotR * 2)).fill()
    let hand = NSBezierPath()
    hand.move(to: c)
    hand.line(to: NSPoint(x: c.x, y: c.y + r * 0.62))
    hand.lineWidth = lw * 0.55
    hand.lineCapStyle = .round
    NSColor(calibratedWhite: 0.15, alpha: 1).setStroke()
    hand.stroke()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for base in [16, 32, 128, 256, 512] {
    try! render(base).write(to: out.appendingPathComponent("icon_\(base)x\(base).png"))
    try! render(base * 2).write(to: out.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
