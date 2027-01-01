#if os(macOS)
import AppKit
import Combine

/// A named, colored set of tabs. Membership lives on each window (`TerminalWindow.booGroup`)
/// so it follows the tab through window restoration.
struct BooGroup: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = "New Group"
    var color: TerminalTabColor = .none
    var collapsed = false
    var pinned = false
}

/// A saved tab setup, opened from the sidebar's right-click menu.
struct BooTabConfig: Codable, Identifiable {
    var id = UUID()
    var name: String
    var directory: String
    var command: String
    var color: TerminalTabColor
    /// Set when the config has splits; the folder and command above are then unused.
    var layout: BooPaneLayout?

    var surface: Boo.SurfaceConfiguration {
        if let layout { return layout.surface }
        var surface = Boo.SurfaceConfiguration()
        let path = (directory as NSString).expandingTildeInPath
        if !path.isEmpty { surface.workingDirectory = path }
        // Typed into the shell, so the tab stays open after the command ends.
        if !command.isEmpty { surface.initialInput = command + "\n" }
        return surface
    }
}

/// State shared by the sidebars of all tabs: each native tab is its own window with its own
/// sidebar, so anything kept per view would be lost on every tab switch.
enum BooDrag {
    case tab(NSWindow)
    case group(UUID)
}

/// The insertion line: above or below the row, header or empty space named by `key`.
struct BooDropMark: Equatable {
    let key: String
    let after: Bool
}

final class BooStore: ObservableObject {
    static let shared = BooStore()
    private static let key = "BooGroups"

    enum Target: Equatable {
        /// A sidebar row: a tab, or one pane of a split tab.
        case row(String)
        case group(UUID)
    }

    private static let configsKey = "BooTabConfigs"

    @Published var groups: [BooGroup] { didSet { save() } }
    @Published var configs: [BooTabConfig] {
        didSet { UserDefaults.boo.set(try? JSONEncoder().encode(configs), forKey: Self.configsKey) }
    }
    @Published var editing: Target?
    @Published var query = ""
    @Published var revision = 0
    /// The last output being filtered, and in which window.
    @Published var filtering: (window: ObjectIdentifier, lines: [String])?
    /// The window showing its recent commands.
    @Published var history: ObjectIdentifier?
    /// What the sidebar is dragging, and where it would land.
    @Published var drag: BooDrag?
    @Published var dropMark: BooDropMark?
    /// The window showing the tab switcher.
    @Published var switching: ObjectIdentifier?
    /// Windows where typing goes to every split.
    @Published var broadcasting: Set<ObjectIdentifier> = []

    private var lastClick: (target: Target, time: TimeInterval)?

    /// What is needed to reopen a closed tab. Its processes are gone; only the setup comes back.
    struct ClosedTab: Codable {
        let directory: String?
        let title: String?
        let color: TerminalTabColor
        let group: UUID?
    }

    static let closedKey = "BooClosedTabs"

    @Published private(set) var closedTabs: [ClosedTab] =
        (UserDefaults.boo.data(forKey: BooStore.closedKey))
            .flatMap { try? JSONDecoder().decode([ClosedTab].self, from: $0) } ?? [] {
        didSet { UserDefaults.boo.set(try? JSONEncoder().encode(closedTabs), forKey: Self.closedKey) }
    }

    func remember(_ controller: BaseTerminalController) {
        let window = controller.window as? TerminalWindow
        closedTabs.append(ClosedTab(
            directory: controller.focusedSurface?.pwd,
            title: controller.titleOverride,
            color: window?.tabColor ?? .none,
            group: window?.booGroup))
        closedTabs = Array(closedTabs.suffix(50))
    }

    func reopenClosedTab(from parent: NSWindow, boo: Boo.App, at index: Int? = nil) {
        guard !closedTabs.isEmpty else { return }
        let tab = closedTabs.remove(at: index ?? closedTabs.count - 1)
        var config = Boo.SurfaceConfiguration()
        config.workingDirectory = tab.directory
        guard let controller = TerminalController.newTab(boo, from: parent, withBaseConfig: config),
              let window = controller.window as? TerminalWindow else { return }
        controller.titleOverride = tab.title
        window.tabColor = tab.color
        window.booGroup = tab.group
        arrangeLater(window)
    }

    func open(_ config: BooTabConfig, from parent: NSWindow, boo: Boo.App) {
        guard let controller = TerminalController.newTab(boo, from: parent, withBaseConfig: config.surface),
              let window = controller.window as? TerminalWindow else { return }
        controller.titleOverride = config.name
        window.tabColor = config.color
        arrangeLater(window)
        if let layout = config.layout {
            // Splits need the new tab's first pane to be on screen.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                guard let view = controller.surfaceTree.first(where: { _ in true }) else { return }
                layout.build(at: view, in: controller)
            }
        }
    }

    /// Asks for a config, prefilled from the current tab. Reusing a name replaces that config.
    func newConfig(from controller: TerminalController) {
        let window = controller.window as? TerminalWindow
        // A split tab asks for one command per pane; folders come from the panes themselves.
        let layout = controller.surfaceTree.isSplit ? BooPaneLayout(controller.surfaceTree.root) : nil
        let rows: [(String, String)] = layout.map { layout in
            layout.panes.map { ("Command in \(($0.directory as NSString).abbreviatingWithTildeInPath)", "") }
        } ?? [("Folder", controller.focusedSurface?.pwd ?? ""), ("Command", "")]
        let fields = ([("Name", controller.titleOverride ?? "")] + rows).map { label, value in
            let field = NSTextField(string: value)
            field.placeholderString = label
            field.setAccessibilityLabel(label)
            field.widthAnchor.constraint(equalToConstant: 280).isActive = true
            return field
        }
        let stack = NSStackView(views: fields)
        stack.orientation = .vertical
        stack.frame = NSRect(origin: .zero, size: stack.fittingSize)

        let alert = NSAlert()
        alert.messageText = "New Tab Config"
        alert.informativeText = "The command is optional and runs when the tab opens."
        alert.accessoryView = stack
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = fields[0]
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let name = fields[0].stringValue.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        configs.removeAll { $0.name == name }
        configs.append(BooTabConfig(
            name: name,
            directory: layout == nil ? fields[1].stringValue : "",
            command: layout == nil ? fields[2].stringValue : "",
            color: window?.tabColor ?? .none,
            layout: layout?.with(commands: fields.dropFirst().map(\.stringValue))))
    }

    func newTabInNewGroup(from parent: NSWindow, boo: Boo.App) {
        guard let window = TerminalController.newTab(boo, from: parent)?.window else { return }
        // The new window joins the tab group on a later run loop turn.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { self.newGroup(with: window) }
    }

    private func arrangeLater(_ window: NSWindow) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { self.arrange(window) }
    }

    private init() {
        let data = UserDefaults.boo.data(forKey: Self.key)
        groups = data.flatMap { try? JSONDecoder().decode([BooGroup].self, from: $0) } ?? []
        let saved = UserDefaults.boo.data(forKey: Self.configsKey)
        configs = saved.flatMap { try? JSONDecoder().decode([BooTabConfig].self, from: $0) } ?? []
    }

    private func save() {
        UserDefaults.boo.set(try? JSONEncoder().encode(groups), forKey: Self.key)
    }

    /// Double-click detection that survives the first click switching to another window.
    func isDoubleClick(_ target: Target) -> Bool {
        let now = ProcessInfo.processInfo.systemUptime
        let double = lastClick.map { $0.target == target && now - $0.time < NSEvent.doubleClickInterval } ?? false
        lastClick = double ? nil : (target, now)
        return double
    }

    func group(_ id: UUID?) -> BooGroup? { groups.first { $0.id == id } }

    func update(_ id: UUID, _ change: (inout BooGroup) -> Void) {
        guard let index = groups.firstIndex(where: { $0.id == id }) else { return }
        change(&groups[index])
    }

    // MARK: Ordering

    /// Splits tabs (given as their group IDs, in tab order) into blocks of indices: one per
    /// group with all its members, one per ungrouped tab. Pinned groups come first.
    static func blocks(_ keys: [UUID?], pinned: Set<UUID>) -> [[Int]] {
        var blocks: [[Int]] = []
        var position: [UUID: Int] = [:]
        for (index, key) in keys.enumerated() {
            if let key, let at = position[key] {
                blocks[at].append(index)
            } else {
                if let key { position[key] = blocks.count }
                blocks.append([index])
            }
        }
        let isPinned = { (block: [Int]) in keys[block[0]].map(pinned.contains) ?? false }
        return blocks.filter(isPinned) + blocks.filter { !isPinned($0) }
    }

    func groupID(of window: NSWindow) -> UUID? {
        guard let id = (window as? TerminalWindow)?.booGroup, group(id) != nil else { return nil }
        return id
    }

    /// The window's tabs as blocks, in the order they should be shown.
    func blocks(of window: NSWindow) -> [[NSWindow]] {
        let tabs = window.tabbedWindows ?? [window]
        let pinned = Set(groups.filter(\.pinned).map(\.id))
        return Self.blocks(tabs.map(groupID(of:)), pinned: pinned).map { $0.map { tabs[$0] } }
    }

    /// Reorders the native tabs so groups stay contiguous and ⌘1–9 match the sidebar.
    func arrange(_ window: NSWindow) {
        apply(blocks(of: window).flatMap { $0 }, to: window)
    }

    private func apply(_ order: [NSWindow], to window: NSWindow) {
        revision += 1
        guard let tabGroup = window.tabGroup, tabGroup.windows.count == order.count else { return }
        var current = tabGroup.windows
        guard current != order else { return }
        let selected = tabGroup.selectedWindow
        for index in order.indices where current[index] !== order[index] {
            tabGroup.removeWindow(order[index])
            current[index].addTabbedWindowSafely(order[index], ordered: .below)
            current = tabGroup.windows
        }
        selected?.makeKeyAndOrderFront(nil)
        (selected?.windowController as? TerminalController)?.relabelTabs()
    }

    // MARK: Actions

    func setGroup(_ id: UUID?, of window: NSWindow) {
        (window as? TerminalWindow)?.booGroup = id
        arrange(window)
    }

    func newGroup(with window: NSWindow) {
        // Forget groups that no open tab belongs to any more.
        let used = Set(NSApp.windows.compactMap { ($0 as? TerminalWindow)?.booGroup })
        groups.removeAll { !used.contains($0.id) }
        let group = BooGroup()
        groups.append(group)
        setGroup(group.id, of: window)
        editing = .group(group.id)
    }

    /// Moves a whole group one block up (-1) or down (+1).
    func moveGroup(_ id: UUID, by offset: Int, in window: NSWindow) {
        var blocks = blocks(of: window)
        guard let from = blocks.firstIndex(where: { groupID(of: $0[0]) == id }),
              blocks.indices.contains(from + offset) else { return }
        blocks.swapAt(from, from + offset)
        apply(blocks.flatMap { $0 }, to: window)
    }

    // MARK: Drag and drop

    /// The new order after putting `moving` next to `target`, or nil if there is nothing to do.
    static func moved<T: Equatable>(_ moving: [T], in order: [T], beside target: [T], after: Bool) -> [T]? {
        let target = target.filter { !moving.contains($0) }
        guard moving.allSatisfy(order.contains),
              let anchor = after ? target.last : target.first else { return nil }
        var result = order.filter { !moving.contains($0) }
        guard let index = result.firstIndex(of: anchor) else { return nil }
        result.insert(contentsOf: moving, at: after ? index + 1 : index)
        return result
    }

    /// Drops what is being dragged next to `target`. A tab takes `group` as its group; a dragged
    /// group keeps its tabs together and never goes inside another one.
    func drop(beside target: [NSWindow], after: Bool, joining group: UUID?) -> Bool {
        defer { drag = nil; dropMark = nil }
        guard let drag, let first = target.first else { return false }
        let blocks = blocks(of: first)
        let order = blocks.flatMap { $0 }
        switch drag {
        case .tab(let tab):
            guard let new = Self.moved([tab], in: order, beside: target, after: after) else { return false }
            (tab as? TerminalWindow)?.booGroup = group
            apply(new, to: first)
        case .group(let id):
            guard let moving = blocks.first(where: { groupID(of: $0[0]) == id }),
                  let block = blocks.first(where: { $0.contains(first) }),
                  let new = Self.moved(moving, in: order, beside: block, after: after) else { return false }
            apply(new, to: first)
        }
        return true
    }

    /// Moves a tab to the end of the list, outside any group.
    func moveToEnd(_ moving: NSWindow) {
        var order = blocks(of: moving).flatMap { $0 }
        order.removeAll { $0 === moving }
        order.append(moving)
        (moving as? TerminalWindow)?.booGroup = nil
        apply(order, to: moving)
        arrange(moving)
    }

    func newTab(in id: UUID, after member: NSWindow, boo: Boo.App) {
        var config = Boo.SurfaceConfiguration()
        config.workingDirectory = (member.windowController as? BaseTerminalController)?.focusedSurface?.pwd
        guard let controller = TerminalController.newTab(boo, from: member, withBaseConfig: config),
              let window = controller.window else { return }
        (window as? TerminalWindow)?.booGroup = id
        update(id) { $0.collapsed = false }
        arrangeLater(window)
    }

    /// Closes several tabs, asking once if any of them still has a process running.
    func close(_ windows: [NSWindow]) {
        let controllers = windows.compactMap { $0.windowController as? TerminalController }
        if controllers.contains(where: { $0.surfaceTree.contains(where: { $0.needsConfirmQuit }) }) {
            let alert = NSAlert()
            alert.messageText = "Close \(controllers.count) tabs?"
            alert.informativeText = "Some of them still have a running process, which will be killed."
            alert.addButton(withTitle: "Close")
            alert.addButton(withTitle: "Cancel")
            alert.alertStyle = .warning
            guard alert.runModal() == .alertFirstButtonReturn else { return }
        }
        controllers.forEach { $0.closeTabImmediately() }
        revision += 1
    }
}
#endif
