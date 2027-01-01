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

// The `macos-icon` alternates: the same ghost, filtered.
func filtered(_ path: String, _ name: String, _ filters: [(String, [String: Any])]) {
    var image = CIImage(contentsOf: URL(fileURLWithPath: path))!
    let extent = image.extent
    for (filter, values) in filters {
        image = image.applyingFilter(filter, parameters: values).cropped(to: extent)
    }
    let out = "macos/Assets.xcassets/Alternate Icons/\(name)Image.imageset/macOS-AppIcon-1024px.png"
    try! CIContext().writePNGRepresentation(of: image, to: URL(fileURLWithPath: out), format: .RGBA8,
                                           colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!)
}
let base = dir + "macOS-AppIcon-1024px.png"
func mono(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> (String, [String: Any]) {
    ("CIColorMonochrome", ["inputColor": CIColor(red: r, green: g, blue: b), "inputIntensity": 0.9])
}
filtered(base, "Blueprint", [mono(0.25, 0.5, 0.95)])
filtered(base, "Chalkboard", [("CIPhotoEffectNoir", [:])])
filtered(base, "Glass", [("CIBloom", ["inputRadius": 18, "inputIntensity": 0.7]), ("CIColorControls", ["inputSaturation": 0.6])])
filtered(base, "Holographic", [("CIHueAdjust", ["inputAngle": 1.9]), ("CIVibrance", ["inputAmount": 0.6])])
filtered(base, "Microchip", [mono(0.2, 0.85, 0.45)])
filtered(base, "Paper", [("CIColorInvert", [:]), ("CIHueAdjust", ["inputAngle": Double.pi])])
filtered(base, "Retro", [("CISepiaTone", ["inputIntensity": 0.85])])
filtered(base, "Xray", [("CIPhotoEffectNoir", [:]), ("CIColorInvert", [:])])

// The ghost alone, for the custom-color icon: the dark background becomes transparent.
let photo = NSBitmapImageRep(data: source.tiffRepresentation!)!
let cut = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: photo.pixelsWide, pixelsHigh: photo.pixelsHigh,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
    bytesPerRow: 0, bitsPerPixel: 0)!
for y in 0..<photo.pixelsHigh {
    for x in 0..<photo.pixelsWide {
        let color = photo.colorAt(x: x, y: y)!.usingColorSpace(.deviceRGB)!
        let light = max(color.redComponent, color.greenComponent, color.blueComponent)
        let alpha = min(1, max(0, (light - 0.2) / 0.25))
        var pixel = [Int(color.redComponent * alpha * 255), Int(color.greenComponent * alpha * 255),
                     Int(color.blueComponent * alpha * 255), Int(alpha * 255)]
        cut.setPixel(&pixel, atX: x, y: y)
    }
}
try! cut.representation(using: .png, properties: [:])!
    .write(to: URL(fileURLWithPath: "macos/Assets.xcassets/Custom Icon/CustomIconGhost.imageset/ghosty.png"))
