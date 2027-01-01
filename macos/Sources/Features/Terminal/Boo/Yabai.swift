import AppKit

/// yabai takes every native tab for a separate window and gives it its own tile. Boo knows which
/// windows are one tab group, and its window numbers are yabai's window IDs, so it tells yabai to
/// stack them in a single tile.
enum BooYabai {
    private static let path = ["/opt/homebrew/bin/yabai", "/usr/local/bin/yabai"]
        .first { FileManager.default.isExecutableFile(atPath: $0) }

    static func stack(_ tab: NSWindow, with sibling: NSWindow) {
        guard let path else { return }

        // yabai only knows a new window once it has been on screen.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            let (a, b) = (String(sibling.windowNumber), String(tab.windowNumber))

            // yabai can only be addressed by the window it already has, which is either one.
            run(path, ["-m", "window", a, "--stack", b]) { ok in
                if !ok { run(path, ["-m", "window", b, "--stack", a]) { _ in } }
            }
        }
    }

    private static func run(_ path: String, _ arguments: [String], then: @escaping (Bool) -> Void) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { then($0.terminationStatus == 0) }
        try? process.run()
    }
}
