// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "swift-vt-xcframework",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "swift-vt-xcframework",
            dependencies: ["BooVt"],
            path: "Sources"
        ),
        .binaryTarget(
            name: "BooVt",
            path: "../../zig-out/lib/boo-vt.xcframework"
        ),
    ]
)
