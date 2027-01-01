#if os(macOS)
import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Boo: the vertical/horizontal tab layout. Tabs stay native macOS window tabs; vertical
/// mode hides the native tab bar and draws this sidebar in each tab's window instead.
enum BooTabs {
    static let verticalKey = "BooVerticalTabs"
    static let widthKey = "BooSidebarWidth"
    static let defaultWidth = 240.0
    static let minimumWidth = 180.0
    static let maximumWidth = 480.0
    /// Space between the sidebar's edges and its rows and search bar.
    static let inset = 10.0
    /// Space between the sidebar's edges and the cards of tabs view.
    static let cardMargin = 8.0

    static var isVertical: Bool { UserDefaults.boo.bool(forKey: verticalKey) }

    static func toggle() {
        UserDefaults.boo.set(!isVertical, forKey: verticalKey)
        apply()
    }

    static func apply() {
        for window in NSApp.windows { (window as? TerminalWindow)?.applyBooTabLayout() }
    }

    /// Branch name (or short commit) of the repository containing `directory`.
    static func gitBranch(at directory: String) -> String? {
        var url = URL(fileURLWithPath: directory)
        while true {
            let dotGit = url.appendingPathComponent(".git")
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: dotGit.path, isDirectory: &isDirectory) {
                var gitDir = dotGit
                if !isDirectory.boolValue {
                    // Worktrees and submodules: ".git" is a file pointing at the real directory.
                    guard let text = try? String(contentsOf: dotGit, encoding: .utf8),
                          text.hasPrefix("gitdir: ") else { return nil }
                    let path = text.dropFirst("gitdir: ".count).trimmingCharacters(in: .whitespacesAndNewlines)
                    gitDir = URL(fileURLWithPath: path, relativeTo: url)
                }
                guard let head = try? String(contentsOf: gitDir.appendingPathComponent("HEAD"), encoding: .utf8)
                else { return nil }
                let ref = head.trimmingCharacters(in: .whitespacesAndNewlines)
                let prefix = "ref: refs/heads/"
                return ref.hasPrefix(prefix) ? String(ref.dropFirst(prefix.count)) : String(ref.prefix(7))
            }
            if url.path == "/" { return nil }
            url.deleteLastPathComponent()
        }
    }
}

/// The View menu item that switches layouts.
final class BooTabsMenu: NSObject, NSMenuItemValidation {
    static let shared = BooTabsMenu()

    func install() {
        guard let view = NSApp.mainMenu?.items.first(where: { $0.submenu?.title == "View" })?.submenu
        else { return }
        let item = NSMenuItem(title: "Vertical Tabs", action: #selector(toggle), keyEquivalent: "l")
        item.keyEquivalentModifierMask = [.command, .shift]
        item.target = self
        view.insertItem(item, at: 0)
        let unread = NSMenuItem(title: "Jump to Latest Unread", action: #selector(jump), keyEquivalent: "u")
        unread.keyEquivalentModifierMask = [.command, .shift]
        unread.target = self
        view.insertItem(unread, at: 1)
        let switcher = NSMenuItem(title: "Switch Tab…", action: #selector(showSwitcher), keyEquivalent: "p")
        switcher.target = self
        view.insertItem(switcher, at: 2)
        let broadcast = NSMenuItem(title: "Type into All Panes", action: #selector(toggleBroadcast), keyEquivalent: "")
        broadcast.target = self
        view.insertItem(broadcast, at: 3)
        view.insertItem(.separator(), at: 4)
        let blocks: [(String, Selector, String)] = [
            ("Copy Last Output", #selector(copyOutput), "c"),
            ("Select Last Output", #selector(selectOutput), "a"),
            ("Filter Last Output…", #selector(filterOutput), "l"),
            ("Recent Commands…", #selector(showCommands), "p"),
        ]
        for (index, block) in blocks.enumerated() {
            let item = NSMenuItem(title: block.0, action: block.1, keyEquivalent: block.2)
            item.keyEquivalentModifierMask = [.command, .option]
            item.target = self
            view.insertItem(item, at: 5 + index)
        }
        view.insertItem(.separator(), at: 9)
        let settings = NSMenuItem(title: "Sidebar Settings…", action: #selector(showSettings), keyEquivalent: "")
        settings.target = self
        view.insertItem(settings, at: 10)
        view.insertItem(.separator(), at: 11)
    }

    @objc private func toggle() { BooTabs.toggle() }

    private var focused: Boo.SurfaceView? {
        (NSApp.keyWindow?.windowController as? BaseTerminalController)?.focusedSurface
    }

    /// Beeps when there is no output to act on, such as without shell integration.
    private func withOutput(select: Bool = false, _ body: (String) -> Void) {
        guard let view = focused, let text = BooBlocks.output(of: view, select: select) else {
            NSSound.beep()
            return
        }
        body(text)
    }

    @objc private func copyOutput() { withOutput { BooBlocks.copy($0) } }

    @objc private func selectOutput() { withOutput(select: true) { _ in } }

    @objc private func filterOutput() {
        guard let window = NSApp.keyWindow else { return }
        withOutput { BooStore.shared.filtering = (ObjectIdentifier(window), BooOutputFilter.lines($0)) }
    }

    @objc private func showCommands() {
        guard let window = NSApp.keyWindow else { return }
        BooStore.shared.history = ObjectIdentifier(window)
    }

    @MainActor @objc private func showSettings() { BooSettingsTab.show(.tabs) }

    @objc private func showSwitcher() {
        BooStore.shared.switching = NSApp.keyWindow.map(ObjectIdentifier.init)
    }

    @objc private func toggleBroadcast() {
        guard let window = NSApp.keyWindow else { return }
        BooStore.shared.broadcasting.formSymmetricDifference([ObjectIdentifier(window)])
    }

    @objc private func jump() { BooActivity.shared.jumpToLatestUnread() }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        if item.action == #selector(toggleBroadcast) {
            item.state = NSApp.keyWindow.map { BooStore.shared.broadcasting.contains(ObjectIdentifier($0)) } == true ? .on : .off
            let controller = NSApp.keyWindow?.windowController as? BaseTerminalController
            return item.state == .on || controller?.surfaceTree.isSplit == true
        }
        guard item.action == #selector(toggle) else { return true }
        item.state = BooTabs.isVertical ? .on : .off
        return true
    }
}

/// Places the sidebar beside the terminal when vertical tabs are on.
struct BooLayout<Content: View>: View {
    weak var controller: TerminalController?
    @ViewBuilder let content: Content

    @AppStorage(BooTabs.verticalKey, store: .boo) private var vertical = false

    @ObservedObject private var store = BooStore.shared
    /// Redraws when this tab is turned into the settings tab.
    @ObservedObject private var settingsStore = BooSettingsStore.shared

    private var settings: Bool { controller?.booSettings ?? false }

    var body: some View {
        HStack(spacing: 0) {
            if vertical, let controller { BooSidebar(controller: controller) }
            // The settings tab keeps its terminal, unseen, so that shortcuts still reach it.
            content
                .opacity(settings ? 0 : 1)
                .overlay { if settings, let controller { BooSettingsPage(boo: controller.boo) } }
        }
        // Separates the title bar from everything below. Drawn over the content, not beside it:
        // a strip of its own would have no background and the desktop would show through.
        .overlay(alignment: .top) {
            if vertical { Color.primary.opacity(0.1).frame(height: 1).allowsHitTesting(false) }
        }
        .overlay {
            if let window = controller?.window, store.switching == ObjectIdentifier(window) {
                BooSwitcher(isPresented: Binding(get: { true }, set: { shown in
                    guard !shown else { return }
                    store.switching = nil
                    if let view = controller?.focusedSurface { Boo.moveFocus(to: view) }
                }))
            }
            if let window = controller?.window, store.history == ObjectIdentifier(window),
               let surface = controller?.focusedSurface {
                BooCommandHistory(surface: surface, isPresented: Binding(get: { true }, set: { shown in
                    guard !shown else { return }
                    store.history = nil
                    Boo.moveFocus(to: surface)
                }))
            }
            if let window = controller?.window, let filtering = store.filtering,
               filtering.window == ObjectIdentifier(window) {
                BooOutputFilter(lines: filtering.lines, isPresented: Binding(get: { true }, set: { shown in
                    guard !shown else { return }
                    store.filtering = nil
                    if let view = controller?.focusedSurface { Boo.moveFocus(to: view) }
                }))
            }
        }
    }
}

private struct BooTab: Identifiable {
    let window: NSWindow
    /// Set when viewing as panes: the split pane this row stands for.
    let surface: Boo.SurfaceView?
    let id: String
    /// The terminal's own title, which is what renaming edits.
    let name: String
    let branch: String?
    let folder: String
    /// The folders and branches one per line, for summary rows.
    let folders: [String]
    let branches: [String]
    /// The full path of the row's folder, for running git in it.
    let directory: String
    let color: TerminalTabColor
    let shortcut: String
    let surfaces: [UUID]
    let symbol: String

    init(_ window: NSWindow, surface: Boo.SurfaceView? = nil, first: Bool = true, summary: Bool = false) {
        let controller = window.windowController as? BaseTerminalController
        self.window = window
        self.surface = surface
        self.id = surface?.id.uuidString ?? "tab-\(window.windowNumber)"
        let split = controller?.surfaceTree.isSplit ?? false
        self.name = surface.flatMap { split ? $0.title : nil } ?? window.title
        let settings = controller?.booSettings ?? false
        self.symbol = settings ? "gearshape" : "terminal"
        let pwd = settings ? "" : (surface ?? controller?.focusedSurface)?.pwd ?? ""
        // A summary row lists the folders and branches of every split in the tab.
        let paths = summary && !settings ? controller?.surfaceTree.compactMap(\.pwd) ?? [] : [pwd]
        let unique = { (values: [String]) in values.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } } }
        let branches = unique(paths.filter { !$0.isEmpty }.compactMap(BooTabs.gitBranch(at:)))
        self.branch = branches.isEmpty ? nil : branches.joined(separator: ", ")
        self.branches = branches
        self.folders = unique(paths.filter { !$0.isEmpty }.map { ($0 as NSString).abbreviatingWithTildeInPath })
        self.folder = folders.joined(separator: ", ")
        self.directory = pwd
        let terminal = window as? TerminalWindow
        self.color = terminal?.tabColor ?? .none
        self.shortcut = first ? terminal?.keyEquivalent ?? "" : ""
        self.surfaces = surface.map { [$0.id] } ?? controller?.surfaceTree.map(\.id) ?? []
    }

    static func rows(_ window: NSWindow, panes: Bool, summary: Bool) -> [BooTab] {
        guard panes, let controller = window.windowController as? BaseTerminalController
        else { return [BooTab(window, summary: summary)] }
        return controller.surfaceTree.enumerated().map { BooTab(window, surface: $1, first: $0 == 0) }
    }

    func title(_ source: BooViewOptions.TitleSource) -> String {
        switch source {
        case .command: name
        case .directory: folder.isEmpty ? name : folder
        case .branch: branch ?? (folder.isEmpty ? name : folder)
        }
    }

    func matches(_ query: String) -> Bool {
        query.isEmpty || [name, branch ?? "", folder].contains { $0.localizedCaseInsensitiveContains(query) }
    }
}

/// A group with its tabs, or a single ungrouped tab.
private struct BooSection: Identifiable {
    let group: BooGroup?
    let tabs: [BooTab]

    var id: String { group?.id.uuidString ?? tabs[0].id }
}

/// The colors offered for groups and tabs: Warp's soft palette instead of the system colors.
private let booColors: [TerminalTabColor] = [.none, .red, .green, .yellow, .blue, .pink, .purple]

private extension TerminalTabColor {
    var booColor: NSColor? {
        let hex: UInt32? = switch self {
        case .none: nil
        case .red, .orange: 0xFF8272
        case .green, .teal: 0xB4FA72
        case .yellow: 0xFEFDC2
        case .blue: 0xA5D5FE
        case .pink: 0xFF8FFD
        case .purple, .graphite: 0xD0D1FE
        }
        return hex.map {
            NSColor(srgbRed: CGFloat($0 >> 16 & 0xFF) / 255, green: CGFloat($0 >> 8 & 0xFF) / 255,
                    blue: CGFloat($0 & 0xFF) / 255, alpha: 1)
        }
    }

    var tint: Color? { booColor.map { Color(nsColor: $0) } }

    func booSwatch(selected: Bool) -> NSImage {
        let color = booColor
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
            let dot = NSBezierPath(ovalIn: rect.insetBy(dx: selected ? 3 : 1.5, dy: selected ? 3 : 1.5))
            if let color {
                color.setFill()
                dot.fill()
            } else {
                NSColor.secondaryLabelColor.setStroke()
                dot.lineWidth = 1.5
                dot.stroke()
                let slash = NSBezierPath()
                slash.move(to: NSPoint(x: 5, y: 5))
                slash.line(to: NSPoint(x: 13, y: 13))
                slash.lineWidth = 1.5
                slash.stroke()
            }
            if selected {
                NSColor.controlAccentColor.setStroke()
                let ring = NSBezierPath(ovalIn: rect.insetBy(dx: 0.75, dy: 0.75))
                ring.lineWidth = 1.5
                ring.stroke()
            }
            return true
        }
        image.isTemplate = false
        return image
    }
}

private struct BooColorPicker: View {
    let selected: TerminalTabColor
    let pick: (TerminalTabColor) -> Void

    var body: some View {
        let picker = Picker("Color", selection: Binding(get: { selected }, set: pick)) {
            ForEach(booColors, id: \.self) { color in
                Label { Text(color.localizedName) } icon: {
                    Image(nsImage: color.booSwatch(selected: color == selected))
                }
                .tag(color)
            }
        }
        if #available(macOS 14.0, *) {
            picker.pickerStyle(.palette)
        } else {
            picker
        }
    }
}

/// A menu label cannot be rotated, so the vertical ⋮ is drawn as its own template image.
private let booMoreImage: NSImage = {
    let image = NSImage(size: NSSize(width: 12, height: 12), flipped: false) { _ in
        for y in [1.5, 5.0, 8.5] { NSBezierPath(ovalIn: NSRect(x: 5, y: y, width: 2, height: 2)).fill() }
        return true
    }
    image.isTemplate = true
    return image
}()

/// Lights up the one button under the pointer.
private struct BooButtonHighlight: ViewModifier {
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .frame(width: 20, height: 20)
            .background(RoundedRectangle(cornerRadius: 4).fill(Color.primary.opacity(hovering ? 0.2 : 0)))
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
    }
}

/// The ⋮ and ✕ buttons of a hovered row or group header. ⋮ opens the right-click menu.
private struct BooHoverActions<Items: View>: View {
    /// Rows get a dark box over their corner; group headers show the bare buttons.
    let boxed: Bool
    let closeLabel: String
    let close: () -> Void
    @ViewBuilder let items: Items

    var body: some View {
        HStack(spacing: 2) {
            Menu { items } label: { Image(nsImage: booMoreImage) }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .fixedSize()
                .modifier(BooButtonHighlight())
                .accessibilityLabel("More actions")
            Button(action: close) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .medium))
                    .modifier(BooButtonHighlight())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(closeLabel)
        }
        .foregroundStyle(.secondary)
        .padding(boxed ? 2 : 0)
        .background {
            if boxed {
                RoundedRectangle(cornerRadius: 5)
                    .fill(Color(nsColor: .windowBackgroundColor))
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Color.primary.opacity(0.12)))
            }
        }
    }
}

/// Inline rename field: Return or clicking away saves, Escape cancels.
private struct BooNameField: View {
    let initial: String
    let commit: (String?) -> Void

    @State private var text = ""
    @State private var done = false
    @FocusState private var focused: Bool

    var body: some View {
        TextField("Name", text: $text)
            .textFieldStyle(.plain)
            .focused($focused)
            .onSubmit { finish(text) }
            .onExitCommand { finish(nil) }
            .onChange(of: focused) { if !$0 { finish(text) } }
            .onAppear {
                text = initial
                // After the window has handed first responder back to the terminal.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { focused = true }
            }
    }

    private func finish(_ value: String?) {
        guard !done else { return }
        done = true
        commit(value)
    }
}

private struct BooSidebar: View {
    weak var controller: TerminalController?

    @AppStorage(BooTabs.widthKey, store: .boo) private var width = BooTabs.defaultWidth
    @ObservedObject private var store = BooStore.shared
    @ObservedObject private var activity = BooActivity.shared
    @AppStorage(BooPaneSession.restoreKey, store: .boo) private var restoreScrollback = true
    @State private var dragStartWidth: Double?
    @State private var showingOptions = false
    @AppStorage(BooViewOptions.unitKey, store: .boo) private var unit = BooViewOptions.Unit.tabs
    @AppStorage(BooViewOptions.tabItemKey, store: .boo) private var tabItem = BooViewOptions.TabItem.focused
    @AppStorage(BooViewOptions.densityKey, store: .boo) private var density = BooViewOptions.Density.compact
    @AppStorage(BooViewOptions.titleKey, store: .boo) private var titleSource = BooViewOptions.TitleSource.command
    @AppStorage(BooViewOptions.metadataKey, store: .boo) private var metadata = BooViewOptions.Metadata.branch
    @AppStorage(BooViewOptions.hoverKey, store: .boo) private var hoverDetails = true
    @AppStorage(BooViewOptions.pullRequestKey, store: .boo) private var showPullRequest = true
    @AppStorage(BooViewOptions.diffKey, store: .boo) private var showDiff = true

    var body: some View {
        // shortcut: polls for title/folder/branch changes; observe each surface if it ever shows up in CPU use.
        TimelineView(.periodic(from: .now, by: 0.5)) { _ in
            list(revision: store.revision)
        }
        .frame(width: clamped(width))
        .background(background)
        .overlay(alignment: .trailing) { resizeHandle }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { note in
            guard let window = controller?.window, note.object as? NSWindow === window else { return }
            DispatchQueue.main.async { store.arrange(window) }
        }
    }

    private func clamped(_ width: Double) -> Double {
        min(max(width, BooTabs.minimumWidth), BooTabs.maximumWidth)
    }

    private var background: Color {
        guard let config = controller?.boo.config else { return .clear }
        return config.backgroundColor.opacity(config.backgroundOpacity)
    }

    private var sections: [BooSection] {
        guard let window = controller?.window else { return [] }
        return store.blocks(of: window).compactMap { block in
            let group = store.group(store.groupID(of: block[0]))
            var tabs = block.flatMap { BooTab.rows($0, panes: unit == .panes, summary: summary) }
            if !(group?.name.localizedCaseInsensitiveContains(store.query) ?? false) {
                tabs = tabs.filter { $0.matches(store.query) }
            }
            return tabs.isEmpty ? nil : BooSection(group: group, tabs: tabs)
        }
    }

    private var summary: Bool { unit == .tabs && tabItem == .summary }

    /// Tabs view shows each group or tab as a separate card; panes view runs edge to edge.
    private var cards: Bool { unit == .tabs }

    private var allTabs: [NSWindow] {
        guard let window = controller?.window else { return [] }
        return store.blocks(of: window).flatMap { $0 }
    }

    /// Only the visible window shows the rename field, so hidden tabs never take focus.
    private func isEditing(_ target: BooStore.Target) -> Bool {
        store.editing == target && controller?.window?.isKeyWindow == true
    }

    private func endEditing() {
        store.editing = nil
        if let surface = controller?.focusedSurface { controller?.window?.makeFirstResponder(surface) }
    }

    private func list(revision _: Int) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                TextField("Search tabs...", text: $store.query)
                    .textFieldStyle(.plain)
                button("slider.horizontal.3", "View options") { showingOptions.toggle() }
                    .popover(isPresented: $showingOptions, arrowEdge: .bottom) { BooViewOptionsPanel() }
                button("plus", "New tab") { controller?.newWindowForTab(nil) }
            }
            .font(.system(size: 13))
            .padding(.horizontal, BooTabs.inset + 2)
            .frame(height: 26)
            ScrollView {
                VStack(spacing: cards ? 6 : 0) {
                    ForEach(sections) { section in
                        if !cards { Divider() }
                        if let group = section.group {
                            groupView(group, section.tabs)
                        } else {
                            looseTab(section.tabs)
                        }
                    }
                    if !cards { Divider() }
                    // Dropping below the list takes a tab to the end, outside any group.
                    Color.clear
                        .frame(height: 60)
                        .booDropZone("end", mark: store.dropMark, line: .top) { _ in
                            guard let last = allTabs.last else { return false }
                            return store.drop(beside: [last], after: true, joining: nil)
                        }
                }
                .padding(.horizontal, cards ? BooTabs.cardMargin : 0)
            }
            // A permanent scroll bar would take its width out of the right margin only.
            .scrollIndicators(.never)
        }
        .padding(.vertical, 8)
        // Rows and headers have their own menus; this one covers the rest of the sidebar.
        .contentShape(Rectangle())
        .contextMenu { sidebarMenu }
    }

    @ViewBuilder private var sidebarMenu: some View {
        ForEach(store.configs) { config in
            Button(config.name) {
                guard let window = controller?.window, let boo = controller?.boo else { return }
                store.open(config, from: window, boo: boo)
            }
        }
        if !store.configs.isEmpty { Divider() }
        Button("New Terminal Tab") { controller?.newWindowForTab(nil) }
            .keyboardShortcut("t", modifiers: .command)
        Button("New Tab Group") {
            guard let window = controller?.window, let boo = controller?.boo else { return }
            store.newTabInNewGroup(from: window, boo: boo)
        }
        Button("New Worktree Tab…") {
            if let controller { BooWorktree.ask(from: controller) }
        }
        Button("New Tab Config…") {
            if let controller { store.newConfig(from: controller) }
        }
        if !store.configs.isEmpty {
            Menu("Delete Tab Config") {
                ForEach(store.configs) { config in
                    Button(config.name) { store.configs.removeAll { $0.id == config.id } }
                }
            }
        }
        Divider()
        Button("Reopen Closed Tab") {
            guard let window = controller?.window, let boo = controller?.boo else { return }
            store.reopenClosedTab(from: window, boo: boo)
        }
        .disabled(store.closedTabs.isEmpty)
        Menu("Recently Closed") {
            ForEach(Array(store.closedTabs.enumerated().reversed()), id: \.offset) { index, tab in
                Button(tab.title ?? (tab.directory as NSString?)?.abbreviatingWithTildeInPath ?? "Terminal") {
                    guard let window = controller?.window, let boo = controller?.boo else { return }
                    store.reopenClosedTab(from: window, boo: boo, at: index)
                }
            }
        }
        .disabled(store.closedTabs.isEmpty)
        Toggle("Restore Scrollback After Quit", isOn: $restoreScrollback)
    }

    private func groupView(_ group: BooGroup, _ tabs: [BooTab]) -> some View {
        let expanded = !group.collapsed || !store.query.isEmpty
        return VStack(spacing: 4) {
            BooHeader(group: group, count: Set(tabs.map(\.window)).count, expanded: expanded,
                      news: activity.summary(of: tabs.flatMap(\.surfaces)),
                      current: !expanded && tabs.contains { $0.window === controller?.window },
                      editing: isEditing(.group(group.id)),
                      toggle: {
                          // A double-click toggles twice, leaving the group as it was, then renames.
                          store.update(group.id) { $0.collapsed.toggle() }
                          if store.isDoubleClick(.group(group.id)) { store.editing = .group(group.id) }
                      },
                      close: { store.close(allTabs.filter { store.groupID(of: $0) == group.id }) },
                      rename: { name in
                          if let name, !name.isEmpty { store.update(group.id) { $0.name = name } }
                          endEditing()
                      },
                      menu: { groupMenu(group) })
                .contextMenu { groupMenu(group) }
                .booDragSource { store.drag = .group(group.id) }
                // Upper half: before the group. Lower half: into it, or after it for a dragged group.
                .booDropZone("group:" + group.id.uuidString, mark: store.dropMark) { after in
                    let members = allTabs.filter { store.groupID(of: $0) == group.id }
                    if case .group = store.drag { return store.drop(beside: members, after: after, joining: nil) }
                    return store.drop(beside: Array(members.prefix(1)), after: false, joining: after ? group.id : nil)
                }
            if expanded {
                ForEach(tabs) { row($0, in: group) }
            }
        }
        .padding(.horizontal, cards ? 4 : BooTabs.inset)
        .padding(.vertical, cards ? 4 : 6)
        .background(group.color.tint?.opacity(0.14) ?? Color.primary.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: cards ? 6 : 0))
    }

    /// The rows of a tab that belongs to no group.
    private func looseTab(_ tabs: [BooTab]) -> some View {
        VStack(spacing: 4) {
            ForEach(tabs) { row($0, in: nil) }
        }
        .padding(.horizontal, cards ? 4 : BooTabs.inset)
        .padding(.vertical, cards ? 4 : 6)
        .background(Color.primary.opacity(cards ? 0.04 : 0))
        .clipShape(RoundedRectangle(cornerRadius: cards ? 6 : 0))
    }

    private func row(_ tab: BooTab, in group: BooGroup?) -> some View {
        let current = tab.window === controller?.window
        // Badges need the expanded layout and a repository.
        let branch = !summary && density == .expanded ? tab.branch : nil
        let status = BooRepoStatus.shared
        let news = activity.summary(of: tab.surfaces)
        return BooRow(
            tab: tab,
            state: news.state,
            unread: news.unread,
            failure: news.failure,
            title: tab.title(summary ? .command : titleSource),
            metadata: metadata,
            expanded: summary || density == .expanded,
            summary: summary,
            diff: showDiff && branch != nil ? status.diff(in: tab.directory) : nil,
            pullRequest: showPullRequest ? branch.flatMap { status.pullRequest(in: tab.directory, branch: $0) } : nil,
            hoverDetails: hoverDetails,
            selected: current && (tab.surface == nil || tab.surface === controller?.focusedSurface),
            editing: isEditing(.row(tab.id)),
            select: {
                let double = store.isDoubleClick(.row(tab.id))
                select(tab)
                if double { store.editing = .row(tab.id) }
            },
            close: { close(tab) },
            rename: { name in
                // An empty name goes back to the title the terminal reports.
                if let name, name != tab.name { setName(name, of: tab) }
                endEditing()
            },
            menu: { tabMenu(tab, in: group) })
            .contextMenu { tabMenu(tab, in: group) }
            .booDragSource { store.drag = .tab(tab.window) }
            .booDropZone(tab.id.debugDescription, mark: store.dropMark) { after in
                store.drop(beside: [tab.window], after: after, joining: store.groupID(of: tab.window))
            }
    }

    private func splitController(of tab: BooTab) -> BaseTerminalController? {
        let controller = tab.window.windowController as? BaseTerminalController
        return controller?.surfaceTree.isSplit == true ? controller : nil
    }

    private func select(_ tab: BooTab) {
        select(tab.window)
        if let surface = tab.surface {
            (tab.window.windowController as? BaseTerminalController)?.focusSurface(surface)
        }
    }

    /// Closes just the pane when the row is one of several in a split tab.
    private func close(_ tab: BooTab) {
        if let surface = tab.surface, let split = splitController(of: tab) {
            select(tab.window)
            split.closeSurface(surface)
        } else {
            perform(tab.window) { $0.closeTab(nil) }
        }
    }

    private func setName(_ name: String, of tab: BooTab) {
        if let surface = tab.surface, splitController(of: tab) != nil {
            surface.titleOverride = name
        } else {
            (tab.window.windowController as? BaseTerminalController)?.titleOverride = name.isEmpty ? nil : name
        }
    }

    private func button(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).frame(width: 22, height: 22).contentShape(Rectangle())
        }
            .buttonStyle(.plain)
            .help(label)
            .accessibilityLabel(label)
    }

    @ViewBuilder private func groupMenu(_ group: BooGroup) -> some View {
        let all = allTabs
        let members = all.filter { store.groupID(of: $0) == group.id }
        let first = all.firstIndex { members.contains($0) } ?? 0
        let last = all.lastIndex { members.contains($0) } ?? 0

        Button(group.pinned ? "Unpin Group" : "Pin Group") {
            store.update(group.id) { $0.pinned.toggle() }
            if let window = controller?.window { store.arrange(window) }
        }
        Divider()
        Button("Ungroup Tabs") {
            members.forEach { ($0 as? TerminalWindow)?.booGroup = nil }
            store.groups.removeAll { $0.id == group.id }
        }
        Button("New Tab in Group") {
            guard let member = members.last, let boo = controller?.boo else { return }
            store.newTab(in: group.id, after: member, boo: boo)
        }
        Divider()
        Button("Move Group Up") {
            if let window = controller?.window { store.moveGroup(group.id, by: -1, in: window) }
        }
        Button("Move Group Down") {
            if let window = controller?.window { store.moveGroup(group.id, by: 1, in: window) }
        }
        Divider()
        Button("Rename") { store.editing = .group(group.id) }
        Divider()
        Button("Close All Tabs in Group") { store.close(members) }
        Button("Close Other Tabs") { store.close(all.filter { !members.contains($0) }) }
            .disabled(members.count == all.count)
        Button("Close Tabs Above") { store.close(Array(all[..<first])) }
            .disabled(first == 0)
        Button("Close Tabs Below") { store.close(Array(all.dropFirst(last + 1))) }
            .disabled(last >= all.count - 1)
        Divider()
        BooColorPicker(selected: group.color) { color in store.update(group.id) { $0.color = color } }
    }

    @ViewBuilder private func tabMenu(_ tab: BooTab, in group: BooGroup?) -> some View {
        let all = allTabs
        let index = all.firstIndex(of: tab.window) ?? 0
        let others = store.groups.filter { other in
            other.id != group?.id && all.contains { store.groupID(of: $0) == other.id }
        }

        Button("New Group with Tab") { store.newGroup(with: tab.window) }
        if !others.isEmpty {
            Menu("Move to Group") {
                ForEach(others) { other in
                    Button(other.name) { store.setGroup(other.id, of: tab.window) }
                }
            }
        }
        if group != nil {
            Button("Remove from Group") { store.moveToEnd(tab.window) }
        }
        Divider()
        Button("Rename") {
            select(tab)
            store.editing = .row(tab.id)
        }
        Button("Reset Name") { setName("", of: tab) }
        Divider()
        Button("Close Tab") { perform(tab.window) { $0.closeTab(nil) } }
        Button("Close Other Tabs") { store.close(all.filter { $0 !== tab.window }) }
            .disabled(all.count < 2)
        Button("Close Tabs Above") { store.close(Array(all[..<index])) }
            .disabled(index == 0)
        Button("Close Tabs Below") { store.close(Array(all.dropFirst(index + 1))) }
            .disabled(index >= all.count - 1)
        Divider()
        BooColorPicker(selected: tab.color) { color in
            (tab.window as? TerminalWindow)?.tabColor = color
            store.revision += 1
        }
    }

    private func select(_ window: NSWindow) {
        window.makeKeyAndOrderFront(nil)
    }

    /// Selects the tab first so any confirmation sheet appears on a visible window.
    private func perform(_ window: NSWindow, _ action: (TerminalController) -> Void) {
        guard let target = window.windowController as? TerminalController else { return }
        select(window)
        action(target)
    }

    /// The edge line sits exactly on the sidebar's edge; the wider clear strip is the drag target.
    private var resizeHandle: some View {
        Color.clear
            .frame(width: 8)
            .overlay(alignment: .trailing) { Color.primary.opacity(0.1).frame(width: 1) }
            .contentShape(Rectangle())
            .onHover { inside in
                if inside { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
            }
            .gesture(DragGesture(coordinateSpace: .global)
                .onChanged { drag in
                    let start = dragStartWidth ?? clamped(width)
                    dragStartWidth = start
                    width = clamped(start + drag.translation.width)
                }
                .onEnded { _ in dragStartWidth = nil })
    }
}

private struct BooIcon: View {
    let symbol: String
    let tint: Color?
    var state = BooState.idle

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 10, weight: .medium))
            .frame(width: 24, height: 24)
            .background(Circle().fill(tint?.opacity(0.3) ?? Color.primary.opacity(0.1)))
            .overlay(alignment: .bottomTrailing) {
                if let badge = state.symbol {
                    Image(systemName: badge)
                        .font(.system(size: 7, weight: .black))
                        .foregroundStyle(.white)
                        .frame(width: 12, height: 12)
                        .background(Circle().fill(state.color))
                        .offset(x: 3, y: 2)
                        .accessibilityLabel(state.label)
                }
            }
    }
}

private extension UTType {
    /// Only the sidebar accepts it, so a dragged tab can't type text into a terminal.
    static let booTab = UTType(exportedAs: "ca.aliz.booTab")
}

private struct BooDropZone: ViewModifier, DropDelegate {
    let key: String
    let mark: BooDropMark?
    /// Draws the line on this edge whichever half the pointer is in.
    let line: VerticalAlignment?
    let perform: (Bool) -> Bool

    @State private var height: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { height = $0 }
            .overlay(alignment: Alignment(horizontal: .center, vertical: edge)) {
                if mark?.key == key {
                    Capsule().fill(Color.accentColor).frame(height: 2)
                        .offset(y: edge == .bottom ? 2 : -2)
                        .allowsHitTesting(false)
                }
            }
            .onDrop(of: [.booTab], delegate: self)
    }

    private var edge: VerticalAlignment { line ?? (mark?.after == true ? .bottom : .top) }

    private func after(_ info: DropInfo) -> Bool { info.location.y > height / 2 }

    func validateDrop(info: DropInfo) -> Bool { BooStore.shared.drag != nil }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        let new = BooDropMark(key: key, after: after(info))
        if BooStore.shared.dropMark != new { BooStore.shared.dropMark = new }
        return DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        if BooStore.shared.dropMark?.key == key { BooStore.shared.dropMark = nil }
    }

    func performDrop(info: DropInfo) -> Bool { perform(after(info)) }
}

private extension View {
    func booDropZone(_ key: String, mark: BooDropMark?, line: VerticalAlignment? = nil,
                     perform: @escaping (Bool) -> Bool) -> some View {
        modifier(BooDropZone(key: key, mark: mark, line: line, perform: perform))
    }

    func booDragSource(_ start: @escaping () -> Void) -> some View {
        onDrag {
            start()
            let provider = NSItemProvider()
            provider.registerDataRepresentation(forTypeIdentifier: UTType.booTab.identifier,
                                                visibility: .ownProcess) { done in
                done(Data(), nil)
                return nil
            }
            return provider
        }
    }
}

private struct BooBadge: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.system(size: 10, weight: .medium))
            .fixedSize()
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
            .background(RoundedRectangle(cornerRadius: 4).fill(Color.primary.opacity(0.1)))
    }
}

private struct BooHeader<Items: View>: View {
    let group: BooGroup
    let count: Int
    let expanded: Bool
    let news: (state: BooState, unread: Bool, failure: String?)
    let current: Bool
    let editing: Bool
    let toggle: () -> Void
    let close: () -> Void
    let rename: (String?) -> Void
    @ViewBuilder let menu: () -> Items

    @State private var hovering = false

    var body: some View {
        HStack(spacing: 10) {
            if expanded {
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 24, height: 24)
            } else {
                BooIcon(symbol: "terminal", tint: nil, state: news.state)
            }
            VStack(alignment: .leading, spacing: 2) {
                if editing {
                    BooNameField(initial: group.name, commit: rename)
                } else {
                    Text(group.name).lineLimit(1)
                }
                Text(count == 1 ? "1 tab" : "\(count) tabs")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .font(.system(size: 13))
            Spacer(minLength: 0)
            if !expanded && news.unread { Circle().fill(Color.accentColor).frame(width: 7, height: 7) }
            if group.pinned { Image(systemName: "pin.fill").font(.system(size: 10)) }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 6)
            .fill(hovering || current
                ? (group.color.tint ?? .primary).opacity(group.color == .none ? 0.1 : 0.28) : .clear))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.primary.opacity(current ? 0.22 : 0)))
        .contentShape(Rectangle())
        .onTapGesture { if !editing { toggle() } }
        .overlay(alignment: .trailing) {
            BooHoverActions(boxed: false, closeLabel: "Close all tabs in group", close: close, items: menu)
                .padding(.trailing, group.pinned ? 24 : 8)
                .opacity(hovering && !editing ? 1 : 0)
                .allowsHitTesting(hovering && !editing)
        }
        .onHover { hovering = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(expanded ? "Expanded" : "Collapsed")
        .accessibilityAction(.default, toggle)
    }
}

private struct BooRow<Items: View>: View {
    let tab: BooTab
    let state: BooState
    let unread: Bool
    let failure: String?
    let title: String
    let metadata: BooViewOptions.Metadata
    let expanded: Bool
    let summary: Bool
    let diff: BooRepoStatus.Diff?
    let pullRequest: BooRepoStatus.PullRequest?
    let hoverDetails: Bool
    let selected: Bool
    let editing: Bool
    let select: () -> Void
    let close: () -> Void
    let rename: (String?) -> Void
    @ViewBuilder let menu: () -> Items

    @State private var hovering = false

    /// A tab's own color fills its row in every state, over whatever color its group has.
    private var fill: Color {
        if let tint = tab.color.tint { return tint.opacity(hovering ? 0.5 : selected ? 0.34 : 0.26) }
        return Color.primary.opacity(selected ? 0.13 : hovering ? 0.07 : 0)
    }

    @ViewBuilder private func detail(_ text: String, branch: Bool) -> some View {
        if !text.isEmpty && text != title {
            HStack(spacing: 3) {
                if branch { Image(systemName: "arrow.triangle.branch") }
                Text(text).lineLimit(1).truncationMode(.tail)
            }
            .font(.system(size: branch ? 10.5 : 12))
            .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var badges: some View {
        if let diff {
            HStack(spacing: 4) {
                Text("+\(diff.added)").foregroundStyle(TerminalTabColor.green.tint ?? .green)
                Text("−\(diff.removed)").foregroundStyle(TerminalTabColor.red.tint ?? .red)
            }
            .modifier(BooBadge())
            .accessibilityLabel("\(diff.added) lines added, \(diff.removed) removed")
        }
        if let pullRequest {
            Button { NSWorkspace.shared.open(pullRequest.url) } label: {
                Label("#\(String(pullRequest.number))", systemImage: "arrow.triangle.pull")
                    .labelStyle(.titleAndIcon)
                    .modifier(BooBadge())
            }
            .buttonStyle(.plain)
            .help("Open pull request")
        }
    }

    var body: some View {
        HStack(alignment: expanded ? .top : .center, spacing: 10) {
            BooIcon(symbol: tab.symbol, tint: tab.color.tint, state: state)
            VStack(alignment: .leading, spacing: 3) {
                if editing {
                    BooNameField(initial: tab.name, commit: rename)
                } else {
                    HStack(spacing: 5) {
                        Text(title).lineLimit(1).fontWeight(unread ? .semibold : .regular)
                        if unread {
                            Circle().fill(Color.accentColor).frame(width: 7, height: 7)
                                .accessibilityLabel("Unread")
                        }
                    }
                }
                if let failure {
                    Text(failure).font(.system(size: 10.5)).foregroundStyle(.red)
                }
                if summary {
                    ForEach(tab.folders, id: \.self) { detail($0, branch: false) }
                    ForEach(tab.branches, id: \.self) { detail($0, branch: true) }
                } else {
                    if expanded || metadata == .directory { detail(tab.folder, branch: false) }
                    if expanded || metadata == .branch {
                        // Outside a repository the folder stands in for the branch.
                        if let branch = tab.branch {
                            detail(branch, branch: true)
                            if diff != nil || pullRequest != nil {
                                HStack(spacing: 4) { badges }
                            }
                        } else if !expanded {
                            detail(tab.folder, branch: false)
                        }
                    }
                }
            }
            .font(.system(size: 13))
            Spacer(minLength: 0)
            Text(tab.shortcut)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .frame(minHeight: 48)
        .background(RoundedRectangle(cornerRadius: 5).fill(fill))
        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Color.primary.opacity(selected ? 0.22 : 0)))
        .contentShape(Rectangle())
        .onTapGesture { if !editing { select() } }
        .overlay(alignment: .topTrailing) {
            BooHoverActions(boxed: true, closeLabel: "Close tab", close: close, items: menu)
                .offset(x: 2, y: -4)
                .opacity(hovering && !editing ? 1 : 0)
                .allowsHitTesting(hovering && !editing)
        }
        .onHover { hovering = $0 }
        .help(hoverDetails ? [tab.name, tab.folder, tab.branch ?? ""].filter { !$0.isEmpty }.joined(separator: "\n") : "")
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, select)
    }
}
#endif
