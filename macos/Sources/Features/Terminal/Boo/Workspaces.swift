#if os(macOS)
import AppKit
import BooKit

/// The splits of a saved tab config, with the folder and command of each pane.
indirect enum BooPaneLayout: Codable, Equatable {
    case pane(directory: String, command: String)
    /// `sideBySide` puts `second` to the right of `first`, otherwise below it.
    case split(sideBySide: Bool, first: BooPaneLayout, second: BooPaneLayout)

    /// Panes left to right, top to bottom: the order they are asked about in.
    var panes: [(directory: String, command: String)] {
        switch self {
        case let .pane(directory, command): [(directory, command)]
        case let .split(_, first, second): first.panes + second.panes
        }
    }

    /// The same layout with these commands, in `panes` order.
    func with(commands: [String]) -> BooPaneLayout {
        switch self {
        case let .pane(directory, command):
            return .pane(directory: directory, command: commands.first ?? command)
        case let .split(sideBySide, first, second):
            let count = first.panes.count
            return .split(sideBySide: sideBySide,
                          first: first.with(commands: Array(commands.prefix(count))),
                          second: second.with(commands: Array(commands.dropFirst(count))))
        }
    }

    var surface: Boo.SurfaceConfiguration {
        let first = panes[0]
        var surface = Boo.SurfaceConfiguration()
        let path = (first.directory as NSString).expandingTildeInPath
        if !path.isEmpty { surface.workingDirectory = path }
        if !first.command.isEmpty { surface.initialInput = first.command + "\n" }
        return surface
    }

    init?(_ node: SplitTree<Boo.SurfaceView>.Node?) {
        switch node {
        case nil: return nil
        case .leaf(let view): self = .pane(directory: view.pwd ?? "", command: "")
        case .split(let split):
            guard let first = BooPaneLayout(split.left), let second = BooPaneLayout(split.right) else { return nil }
            self = .split(sideBySide: split.direction == .horizontal, first: first, second: second)
        }
    }

    /// Splits `view`, which already shows the first pane, until the layout matches.
    func build(at view: Boo.SurfaceView, in controller: BaseTerminalController) {
        guard case let .split(sideBySide, first, second) = self,
              let other = controller.newSplit(at: view, direction: sideBySide ? .right : .down,
                                              baseConfig: second.surface) else { return }
        first.build(at: view, in: controller)
        second.build(at: other, in: controller)
    }
}

enum BooWorktree {
    /// Branch names that are safe to put on a command line and in a folder name.
    static func isValid(branch: String) -> Bool {
        branch.range(of: "^[A-Za-z0-9_][A-Za-z0-9._/-]*$", options: .regularExpression) != nil
            && !branch.contains("..") && !branch.hasSuffix("/")
    }

    static func repository(containing directory: String) -> String? {
        var url = URL(fileURLWithPath: directory)
        while url.path != "/" {
            if FileManager.default.fileExists(atPath: url.appendingPathComponent(".git").path) { return url.path }
            url.deleteLastPathComponent()
        }
        return nil
    }

    /// Next to the repository, so the worktree never shows up inside it.
    static func command(repository: String, branch: String) -> String {
        let path = repository + "-worktrees/" + branch.replacingOccurrences(of: "/", with: "-")
        let quoted = Boo.Shell.quote(path)
        return "git worktree add \(quoted) -b \(branch) && cd \(quoted)"
    }

    /// Asks for a branch name, then runs the command in a new tab where it can be seen.
    @MainActor
    static func ask(from controller: TerminalController) {
        guard let window = controller.window, let pwd = controller.focusedSurface?.pwd,
              let repository = repository(containing: pwd) else { return NSSound.beep() }
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
        field.placeholderString = "Branch name"
        field.setAccessibilityLabel("Branch name")
        let alert = NSAlert()
        alert.messageText = "New Worktree Tab"
        alert.informativeText = "Creates the branch and a worktree next to \((repository as NSString).lastPathComponent)."
        alert.accessoryView = field
        alert.addButton(withTitle: "Create")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let branch = field.stringValue.trimmingCharacters(in: .whitespaces)
        guard isValid(branch: branch) else { return NSSound.beep() }
        var surface = Boo.SurfaceConfiguration()
        surface.workingDirectory = repository
        surface.initialInput = command(repository: repository, branch: branch) + "\n"
        _ = TerminalController.newTab(controller.boo, from: window, withBaseConfig: surface)
    }
}

/// Saved commands from `~/.config/boo/snippets.json` and a repository's `.boo/snippets.json`:
/// `[{"name": "Checkout", "command": "git checkout {branch}"}]`.
struct BooSnippet: Codable, Equatable {
    let name: String
    let command: String

    static func load(_ file: URL) -> [BooSnippet] {
        guard let data = try? Data(contentsOf: file), data.count < 200_000 else { return [] }
        return (try? JSONDecoder().decode([BooSnippet].self, from: data)) ?? []
    }

    /// `{name}` placeholders, once each. `${VAR}` is the shell's and is left alone.
    var parameters: [String] {
        var found: [String] = []
        for match in command.matches(of: /(^|[^$])\{([A-Za-z_][A-Za-z0-9_\- ]*)\}/) {
            let name = String(match.2)
            if !found.contains(name) { found.append(name) }
        }
        return found
    }

    /// The text to type. A snippet can come from a repository, so nothing in it may press
    /// Return or send an escape sequence.
    func text(_ values: [String: String]) -> String {
        var result = command
        for (name, value) in values {
            result = result.replacingOccurrences(of: "{\(name)}", with: value)
        }
        return String(String.UnicodeScalarView(result.unicodeScalars.filter {
            $0.value >= 0x20 && !(0x7f...0x9f).contains($0.value)
        }))
    }

    @MainActor
    func insert(into view: Boo.SurfaceView) {
        var values: [String: String] = [:]
        for parameter in parameters {
            let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
            field.setAccessibilityLabel(parameter)
            let alert = NSAlert()
            alert.messageText = "\(name): \(parameter)"
            alert.accessoryView = field
            alert.addButton(withTitle: "OK")
            alert.addButton(withTitle: "Cancel")
            alert.window.initialFirstResponder = field
            guard alert.runModal() == .alertFirstButtonReturn else { return }
            values[parameter] = field.stringValue
        }
        view.surfaceModel?.sendText(text(values))
    }

    @MainActor
    static func options(for view: Boo.SurfaceView) -> [CommandOption] {
        let personal = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config/boo/snippets.json")
        let repository = view.pwd.flatMap(BooWorktree.repository)
            .map { URL(fileURLWithPath: $0).appendingPathComponent(".boo/snippets.json") }
        let found = load(personal).map { ($0, "Snippet") } + (repository.map(load) ?? []).map { ($0, "Repo snippet") }
        return found.map { snippet, badge in
            CommandOption(title: snippet.name, subtitle: snippet.command, badge: badge) {
                // After the palette has closed, so a parameter prompt is not under it.
                DispatchQueue.main.async { snippet.insert(into: view) }
            }
        }
    }
}

/// Rules from `~/.config/boo/profiles.json` that color a tab by where it is:
/// `[{"folder": "~/work/prod", "color": "red"}, {"host": "prod-*", "color": "red"}]`.
struct BooProfile: Codable, Equatable {
    var folder: String?
    var host: String?
    var color: String?
    /// A Boo config file applied on top of yours while the rule matches: theme, font, opacity.
    var config: String?

    var tabColor: TerminalTabColor? {
        TerminalTabColor.allCases.first { String(describing: $0) == color?.lowercased() }
    }

    func matches(folder pwd: String, host ssh: String?) -> Bool {
        if let host {
            return ssh.map { fnmatch(host, $0, 0) == 0 } ?? false
        }
        guard let folder else { return false }
        let root = (folder as NSString).expandingTildeInPath
        return pwd == root || pwd.hasPrefix(root + "/")
    }

    /// The destination of an `ssh` command line, without the user name.
    static func sshHost(_ arguments: [String]) -> String? {
        guard let program = arguments.first, (program as NSString).lastPathComponent == "ssh" else { return nil }
        let takesValue = Set("BbcDEeFIiJLlmOoPpQRSWw")
        var rest = arguments.dropFirst()
        while let argument = rest.popFirst() {
            if argument.hasPrefix("-") {
                // "-p 22" uses the next argument; "-p22" and "-v" do not.
                if let at = argument.dropFirst().firstIndex(where: takesValue.contains),
                   argument.index(after: at) == argument.endIndex { _ = rest.popFirst() }
                continue
            }
            var host = argument.replacingOccurrences(of: "ssh://", with: "")
            host = host.split(separator: "@").last.map(String.init) ?? host
            return host.split(separator: ":").first.map(String.init)
        }
        return nil
    }

    static func arguments(of pid: Int) -> [String] {
        var mib = [CTL_KERN, KERN_PROCARGS2, Int32(pid)]
        var size = 0
        guard sysctl(&mib, 3, nil, &size, nil, 0) == 0, size > 4 else { return [] }
        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, 3, &buffer, &size, nil, 0) == 0 else { return [] }
        let count = buffer.withUnsafeBytes { Int($0.load(as: Int32.self)) }
        // After the count: the executable path, padding zeros, then the arguments.
        var rest = buffer[4..<size].drop { $0 != 0 }.drop { $0 == 0 }
        var found: [String] = []
        while found.count < count, !rest.isEmpty {
            let word = rest.prefix { $0 != 0 }
            found.append(String(decoding: word, as: UTF8.self))
            rest = rest.dropFirst(word.count + 1)
        }
        return found
    }
}

/// Applies the profile rules. A tab goes back to its own color when nothing matches any more.
@MainActor
final class BooProfiles {
    static let shared = BooProfiles()

    private var timer: Timer?
    private var original: [ObjectIdentifier: (own: TerminalTabColor, applied: TerminalTabColor)] = [:]
    /// The extra config file currently applied to each pane.
    private var themed: [UUID: String] = [:]

    private func theme(_ view: Boo.SurfaceView, with file: String?) {
        guard themed[view.id] != file, let surface = view.surface,
              let base = (NSApp.delegate as? AppDelegate)?.boo.config.config,
              let config = boo_config_clone(base) else { return }
        defer { boo_config_free(config) }
        if let file {
            let path = (file as NSString).expandingTildeInPath
            guard FileManager.default.fileExists(atPath: path) else { return }
            boo_config_load_file(config, path)
        }
        boo_config_finalize(config)
        boo_surface_update_config(surface, config)
        themed[view.id] = file
    }

    func install() {
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.apply() }
        }
    }

    private func apply() {
        let file = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config/boo/profiles.json")
        let rules = (try? Data(contentsOf: file))
            .flatMap { try? JSONDecoder().decode([BooProfile].self, from: $0) } ?? []
        guard !rules.isEmpty || !original.isEmpty || !themed.isEmpty else { return }
        for controller in TerminalController.all {
            guard let window = controller.window as? TerminalWindow,
                  let view = controller.focusedSurface else { continue }
            let host = view.surfaceModel?.foregroundPID.flatMap { BooProfile.sshHost(BooProfile.arguments(of: $0)) }
            let rule = rules.first { $0.matches(folder: view.pwd ?? "", host: host) }
            theme(view, with: rule?.config)
            let color = rule?.tabColor
            let key = ObjectIdentifier(window)
            if let color {
                let own = original[key]?.own ?? window.tabColor
                original[key] = (own, color)
                if window.tabColor != color { window.tabColor = color }
            } else if let saved = original.removeValue(forKey: key), window.tabColor == saved.applied {
                window.tabColor = saved.own
            }
        }
    }
}
#endif
