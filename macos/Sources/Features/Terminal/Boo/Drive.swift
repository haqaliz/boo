#if os(macOS)
import AppKit
import SwiftUI

/// ⌘P: find any pane by title, folder, branch, status or by what is on its screen.
struct BooSwitcher: View {
    @Binding var isPresented: Bool

    var body: some View {
        CommandPaletteView(isPresented: $isPresented, options: panes.map(\.option),
                           matching: { query in Self.outputMatches(query, in: panes) },
                           placeholder: "Find a tab, or text on screen…")
            .frame(maxWidth: 560)
            .shadow(radius: 24)
            .padding(.top, 48)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private struct Pane {
        let option: CommandOption
        let title: String
        let output: () -> String
        let action: () -> Void
    }

    private var panes: [Pane] {
        TerminalController.all.flatMap { controller -> [Pane] in
            controller.surfaceTree.map { surface in
                let title = controller.surfaceTree.isSplit
                    ? surface.title
                    : controller.window?.title ?? surface.title
                let state = BooActivity.shared.summary(of: [surface.id]).state
                let detail = [surface.pwd?.abbreviatedPath,
                              surface.pwd.flatMap { BooTabs.gitBranch(at: $0) },
                              state.label]
                    .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
                let jump = { BooActivity.shared.jump(to: surface.id) }
                return Pane(option: CommandOption(title: title, subtitle: detail, action: jump),
                            title: title, output: { surface.cachedScreenContents.get() }, action: jump)
            }
        }
    }

    private static func outputMatches(_ query: String, in panes: [Pane]) -> [CommandOption] {
        guard query.count >= 3 else { return [] }
        return panes.compactMap { pane in
            guard let line = lastLine(containing: query, in: pane.output()) else { return nil }
            return CommandOption(title: pane.title, subtitle: line, leadingIcon: "text.magnifyingglass",
                                 action: pane.action)
        }
    }

    static func lastLine(containing query: String, in text: String) -> String? {
        text.split(whereSeparator: \.isNewline)
            .last { $0.localizedCaseInsensitiveContains(query) }
            .map { $0.trimmingCharacters(in: .whitespaces) }
    }
}

/// Typing into every split of a tab at once.
enum BooBroadcast {
    private static var forwarding = false

    /// Sends the same key to the other panes. ⌘ shortcuts stay with the focused pane, so that
    /// closing or splitting never happens several times.
    static func forward(_ event: NSEvent, from view: Boo.SurfaceView, _ send: (Boo.SurfaceView) -> Void) {
        guard !forwarding, !event.modifierFlags.contains(.command),
              let controller = view.window?.windowController as? BaseTerminalController,
              let window = view.window, BooStore.shared.broadcasting.contains(ObjectIdentifier(window))
        else { return }
        forwarding = true
        defer { forwarding = false }
        for other in controller.surfaceTree where other !== view { send(other) }
    }
}

/// `boo://tab?dir=/path`, `boo://config/<name>` and `boo://group/<name>`, for scripts.
enum BooLink: Equatable {
    case tab(directory: String)
    case config(name: String)
    case group(name: String)

    init?(_ url: URL) {
        guard url.scheme == "boo",
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        let name = String(parts.path.drop { $0 == "/" })
        switch parts.host {
        case "tab":
            guard let directory = parts.queryItems?.first(where: { $0.name == "dir" })?.value,
                  directory.hasPrefix("/") || directory.hasPrefix("~") else { return nil }
            self = .tab(directory: (directory as NSString).expandingTildeInPath)
        case "config" where !name.isEmpty: self = .config(name: name)
        case "group" where !name.isEmpty: self = .group(name: name)
        default: return nil
        }
    }

    /// Any web page can ask macOS to open a link, so nothing happens until the user agrees.
    @MainActor
    func run(boo: Boo.App) {
        let store = BooStore.shared
        let question: String
        switch self {
        case .tab(let directory): question = "Open a new tab in \(directory)?"
        case .config(let name):
            guard let config = store.configs.first(where: { $0.name == name }) else { return }
            question = "Open the tab config “\(name)”?" + (config.command.isEmpty ? "" : "\nIt runs: \(config.command)")
        case .group(let name):
            guard store.groups.contains(where: { $0.name == name }) else { return }
            question = "Open a new tab in the group “\(name)”?"
        }
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Open a link in Boo?"
        alert.informativeText = question
        alert.addButton(withTitle: "Open")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn,
              let parent = TerminalController.preferredParent?.window ?? TerminalController.all.first?.window
        else { return }
        switch self {
        case .tab(let directory):
            var surface = Boo.SurfaceConfiguration()
            surface.workingDirectory = directory
            _ = TerminalController.newTab(boo, from: parent, withBaseConfig: surface)
        case .config(let name):
            if let config = store.configs.first(where: { $0.name == name }) {
                store.open(config, from: parent, boo: boo)
            }
        case .group(let name):
            if let group = store.groups.first(where: { $0.name == name }) {
                store.newTab(in: group.id, after: parent, boo: boo)
            }
        }
    }
}

/// Receives `boo://` links without changing how the app opens files.
final class BooLinkHandler: NSObject {
    static let shared = BooLinkHandler()

    func install() {
        NSAppleEventManager.shared().setEventHandler(
            self, andSelector: #selector(open(_:reply:)),
            forEventClass: AEEventClass(kInternetEventClass), andEventID: AEEventID(kAEGetURL))
    }

    @objc private func open(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
        guard let text = event.paramDescriptor(forKeyword: AEKeyword(keyDirectObject))?.stringValue,
              let url = URL(string: text), let link = BooLink(url) else { return }
        DispatchQueue.main.async {
            guard let boo = (NSApp.delegate as? AppDelegate)?.boo else { return }
            link.run(boo: boo)
        }
    }
}
#endif
