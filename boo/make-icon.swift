// Masks icon-source.jpeg to Apple's macOS icon grid (824pt rounded square in 1024) at every size.
import AppKit
let source = NSImage(contentsOfFile: "boo/icon-source.jpeg")!
func render(_ px: Int, _ path: String) {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(px) / 1024
    let box = NSRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s)
    NSBezierPath(roundedRect: box, xRadius: 185 * s, yRadius: 185 * s).addClip()
    source.draw(in: box)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}
var images: [String] = []
for pt in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "boo-\(pt)@\(scale)x.png"
        render(pt * scale, "macos/Assets.xcassets/Boo.appiconset/\(name)")
        images.append("{\"filename\":\"\(name)\",\"idiom\":\"mac\",\"scale\":\"\(scale)x\",\"size\":\"\(pt)x\(pt)\"}")
    }
}
try! "{\"images\":[\(images.joined(separator: ","))],\"info\":{\"author\":\"xcode\",\"version\":1}}"
    .write(toFile: "macos/Assets.xcassets/Boo.appiconset/Contents.json", atomically: true, encoding: .utf8)
let dir = "macos/Assets.xcassets/AppIconImage.imageset/"
render(256, dir + "macOS-AppIcon-256px-128pt@2x.png")
render(512, dir + "macOS-AppIcon-512px.png")
render(1024, dir + "macOS-AppIcon-1024px.png")
