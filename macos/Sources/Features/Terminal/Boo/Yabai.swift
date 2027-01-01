import AppKit

/// yabai takes every native tab for a separate window and gives it its own tile. Boo knows which
/// windows are one tab group, and its window numbers are yabai's window IDs, so it tells yabai to
/// stack them in a single tile.
enum BooYabai {
    private static let path = ["/opt/homebrew/bin/yabai", "/usr/local/bin/yabai"]
        .first { FileManager.default.isExecutableFile(atPath: $0) }

    /// Called before a new tab is shown, so that yabai never splits for it: it puts the next window
    /// on top of `parent`'s tile. yabai highlights that tile in its feedback color, which flashes, so
    /// the color is clear for this one call and then put back.
    static func expectTab(beside parent: NSWindow) {
        guard let path, let color = ask(path, ["-m", "config", "insert_feedback_color"]) else { return }
        let setColor = ["-m", "config", "insert_feedback_color"]
        _ = ask(path, setColor + ["0x00000000"])
        _ = ask(path, ["-m", "window", String(parent.windowNumber), "--insert", "stack"])
        _ = ask(path, setColor + [color])
    }

    /// What yabai printed, or nil if it failed. Waits, but not for long, as a tab is opening.
    private static func ask(_ path: String, _ arguments: [String]) -> String? {
        let output = Pipe()
        let done = DispatchSemaphore(value: 0)
        run(path, arguments, output: output) { _ in done.signal() }
        guard done.wait(timeout: .now() + 0.2) == .success else { return nil }
        let data = output.fileHandleForReading.availableData
        return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func stack(_ tab: NSWindow, with sibling: NSWindow) {
        guard let path else { return }

        // For the ways a tab is added without `expectTab`. yabai only knows a new window once
        // it has been on screen.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            let (a, b) = (String(sibling.windowNumber), String(tab.windowNumber))

            // yabai can only be addressed by the window it already has, which is either one.
            run(path, ["-m", "window", a, "--stack", b]) { ok in
                if !ok { run(path, ["-m", "window", b, "--stack", a]) { _ in } }
            }
        }
    }

    private static func run(
        _ path: String, _ arguments: [String], output: Pipe? = nil, then: @escaping (Bool) -> Void
    ) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.standardOutput = output ?? FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { then($0.terminationStatus == 0) }
        try? process.run()
    }
}
