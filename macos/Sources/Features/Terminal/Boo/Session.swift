#if os(macOS)
import AppKit
import Darwin

/// What a restored pane gets back beyond its folder: recent output, and the command that
/// resumes the agent that was running in it.
struct BooPaneSession: Codable, Equatable {
    var scrollback: String
    var resume: String?

    static let restoreKey = "BooRestoreScrollback"
    static let maxLines = 2000

    static var enabled: Bool { UserDefaults.boo.object(forKey: restoreKey) as? Bool ?? true }

    static var directory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(Bundle.main.bundleIdentifier ?? "ca.aliz.boo")
            .appendingPathComponent("session")
    }

    /// The last lines of the screen with every control character removed: the file is replayed
    /// into a terminal, so it must not be able to carry escape sequences.
    static func clean(_ text: String) -> String {
        var lines = text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map { line in
            String(String.UnicodeScalarView(line.unicodeScalars.filter {
                $0 == "\t" || ($0.value >= 0x20 && !(0x7f...0x9f).contains($0.value))
            }))
        }
        while lines.last?.trimmingCharacters(in: .whitespaces).isEmpty == true { lines.removeLast() }
        return lines.suffix(maxLines).joined(separator: "\n")
    }

    /// The command that continues the agent running as `executable`, if it is one we know.
    static func resumeCommand(executable: String, claudeSession: String? = nil) -> String? {
        let parts = executable.lowercased().split(separator: "/")
        if parts.contains("claude") || parts.last == "claude" {
            // Only a real UUID goes on the command line.
            return claudeSession.flatMap(UUID.init(uuidString:)) != nil
                ? "claude --resume \(claudeSession!)" : "claude --continue"
        }
        if parts.last == "opencode" { return "opencode --continue" }
        return nil
    }

    /// The conversation Claude Code says this process is in (`~/.claude/sessions/<pid>.json`).
    static func claudeSession(pid: Int) -> String? {
        let file = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".claude/sessions/\(pid).json")
        guard let data = try? Data(contentsOf: file),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return json["sessionId"] as? String
    }

    /// Saves now and then as well as on quit, so a crash loses at most half a minute.
    static func startAutosave() {
        Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { _ in
            Task { @MainActor in
                guard (NSApp.delegate as? AppDelegate)?.boo.config.windowSaveState != "never" else { return }
                saveAll()
            }
        }
    }

    /// What to print in the restored pane, ending on a fresh line.
    var replay: String {
        guard !scrollback.isEmpty else { return "" }
        return "\u{1b}[2m" + scrollback.replacingOccurrences(of: "\n", with: "\r\n")
            + "\r\n── restored ──\u{1b}[0m\r\n"
    }

    static func write(_ sessions: [UUID: BooPaneSession], to directory: URL = BooPaneSession.directory) {
        let files = FileManager.default
        try? files.removeItem(at: directory)
        guard !sessions.isEmpty else { return }
        try? files.createDirectory(at: directory, withIntermediateDirectories: true,
                                   attributes: [.posixPermissions: 0o700])
        for (id, session) in sessions {
            guard let data = try? JSONEncoder().encode(session) else { continue }
            files.createFile(atPath: directory.appendingPathComponent(id.uuidString).path, contents: data,
                             attributes: [.posixPermissions: 0o600])
        }
    }

    /// Reads and deletes the saved session, so output is never replayed twice or left behind.
    static func take(_ id: UUID, from directory: URL = BooPaneSession.directory) -> BooPaneSession? {
        let file = directory.appendingPathComponent(id.uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(BooPaneSession.self, from: data)
    }

    /// Saves every open pane. Called while quitting, when the panes are still alive.
    @MainActor
    static func saveAll() {
        var sessions: [UUID: BooPaneSession] = [:]
        if enabled {
            for window in NSApp.windows {
                guard let controller = window.windowController as? TerminalController,
                      !controller.booSettings else { continue }
                for view in controller.surfaceTree {
                    var path = [CChar](repeating: 0, count: 4096)
                    var resume: String?
                    if let pid = view.surfaceModel?.foregroundPID,
                       proc_pidpath(Int32(pid), &path, UInt32(path.count)) > 0 {
                        resume = resumeCommand(executable: String(cString: path),
                                               claudeSession: claudeSession(pid: pid))
                    }
                    sessions[view.id] = BooPaneSession(
                        scrollback: clean(view.cachedScreenContents.get()), resume: resume)
                }
            }
        }
        write(sessions)
    }
}
#endif
