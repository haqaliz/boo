// Draws the disk image window's background: `swift boo/make-dmg-background.swift out.png scale`.
// Points match the icon positions in build.sh: Boo at x=170, Applications at x=490, both y=200.
import AppKit

let out = CommandLine.arguments[1]
let scale = CGFloat(Double(CommandLine.arguments[2])!)
let size = CGSize(width: 660, height: 400)
let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale),
                    bitsPerComponent: 8, bytesPerRow: 0, space: rgb,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.scaleBy(x: scale, y: scale)

func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: rgb, components: [CGFloat(hex >> 16 & 0xFF) / 255, CGFloat(hex >> 8 & 0xFF) / 255,
                                          CGFloat(hex & 0xFF) / 255, alpha])!
}

func glow(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ hex: Int, _ alpha: CGFloat) {
    let fade = CGGradient(colorsSpace: rgb, colors: [color(hex, alpha), color(hex, 0)] as CFArray, locations: nil)!
    ctx.drawRadialGradient(fade, startCenter: CGPoint(x: x, y: y), startRadius: 0,
                           endCenter: CGPoint(x: x, y: y), endRadius: radius, options: [])
}

// Off-white, with the icon's colors as a soft light from the corners.
ctx.setFillColor(color(0xF7F7FA))
ctx.fill(CGRect(origin: .zero, size: size))
glow(40, 380, 330, 0x6FD3E3, 0.34)
glow(330, -40, 320, 0xAE98E4, 0.30)
glow(640, 370, 300, 0x86A8EE, 0.28)
glow(640, 20, 280, 0xEDB491, 0.34)

// The arrow, in the same colors as the progress bar.
let arrow = CGMutablePath()
arrow.move(to: CGPoint(x: 272, y: 200))
arrow.addLine(to: CGPoint(x: 386, y: 200))
arrow.move(to: CGPoint(x: 366, y: 218))
arrow.addLine(to: CGPoint(x: 388, y: 200))
arrow.addLine(to: CGPoint(x: 366, y: 182))
ctx.saveGState()
ctx.addPath(arrow.copy(strokingWithWidth: 7, lineCap: .round, lineJoin: .round, miterLimit: 10))
ctx.clip()
let stripes = [0x4FBDD3, 0x6F92E4, 0x9A82D8, 0xCF87BC].map { color($0) }
ctx.drawLinearGradient(CGGradient(colorsSpace: rgb, colors: stripes as CFArray, locations: nil)!,
                       start: CGPoint(x: 268, y: 200), end: CGPoint(x: 392, y: 200), options: [])
ctx.restoreGState()

NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
func text(_ string: String, y: CGFloat, size points: CGFloat, weight: NSFont.Weight, hex: Int) {
    let line = NSAttributedString(string: string, attributes: [
        .font: NSFont.systemFont(ofSize: points, weight: weight),
        .foregroundColor: NSColor(cgColor: color(hex))!,
    ])
    line.draw(at: CGPoint(x: (size.width - line.size().width) / 2, y: y))
}
text("Install Boo", y: 326, size: 26, weight: .semibold, hex: 0x26262C)
text("Drag Boo onto the Applications folder", y: 302, size: 13, weight: .regular, hex: 0x6C6C76)

let png = NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
try! png.write(to: URL(fileURLWithPath: out))
