import AppKit

/// yabai takes every native tab for a separate window and gives it its own tile. Boo knows which
/// windows are one tab group, and its window numbers are yabai's window IDs, so it tells yabai to
/// stack them in a single tile.
enum BooYabai {
    private static let path = ["/opt/homebrew/bin/yabai", "/usr/local/bin/yabai"]
        .first { FileManager.default.isExecutableFile(atPath: $0) }
    private static var lastTab = Date.distantPast
    private static let colorCommand = ["-m", "config", "insert_feedback_color"]
    private static var usualColor: String?
    private static var restore: DispatchWorkItem?
    private static var pending: [ObjectIdentifier: DispatchWorkItem] = [:]

    /// Called before a new tab is shown, so that yabai never splits for it: it puts the next window
    /// on top of `parent`'s tile. yabai highlights that tile in its feedback color, which flashes, so
    /// the color is clear until the tab is up and then put back.
    static func expectTab(beside parent: NSWindow) {
        // Not in a burst of new tabs. yabai has not caught up with the last one, so the call would
        // miss, or switch the pending one off again. `gather` tidies up afterwards.
        let now = Date()
        defer { lastTab = now }
        guard now.timeIntervalSince(lastTab) > 0.5 else { return }

        guard let path, let color = usualColor ?? ask(path, colorCommand) else { return }
        usualColor = color

        // yabai refuses 0x00000000 as a color; this is see-through too.
        _ = ask(path, colorCommand + ["0x00ffffff"])
        _ = ask(path, ["-m", "window", String(parent.windowNumber), "--insert", "stack"])

        // Put back only once the highlight is gone, or it takes the color and flashes after all.
        restore?.cancel()
        let work = DispatchWorkItem {
            usualColor = nil
            run(path, colorCommand + [color]) { _ in }
        }
        restore = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: work)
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

    /// Once tabs stop being added, puts every tab of the group in the first one's tile. This covers
    /// the ways a tab is added without `expectTab`, and whatever yabai split during a burst.
    static func gather(_ window: NSWindow) {
        guard let path, let group = window.tabGroup else { return }
        let key = ObjectIdentifier(group)
        pending[key]?.cancel()

        let work = DispatchWorkItem { [weak group] in
            pending[key] = nil
            guard let tabs = group?.windows, let first = tabs.first else { return }
            for tab in tabs.dropFirst() {
                // Fails harmlessly for a tab that is already in that tile.
                let arguments = ["-m", "window", String(first.windowNumber), "--stack", String(tab.windowNumber)]
                run(path, arguments) { _ in }
            }
        }
        pending[key] = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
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
