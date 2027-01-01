#if os(macOS)
import AppKit
import SwiftUI

enum BooSettingsSection: String, CaseIterable, Identifiable {
    case appearance = "Appearance"
    case text = "Text"
    case window = "Window"
    case tabs = "Tabs & sidebar"
    case terminal = "Terminal"
    case notifications = "Notifications"
    case keyboard = "Keyboard"
    case all = "All settings"
    case about = "About"

    var id: String { rawValue }

    /// The options shown on the section's page, by group.
    var groups: [(title: String, keys: [String])] {
        switch self {
        case .appearance: [
            ("Theme", ["theme", "background", "foreground", "cursor-color"]),
            ("Transparency", ["background-opacity", "background-blur"]),
            ("Icon", ["macos-icon"]),
        ]
        case .text: [
            ("Font", ["font-family", "font-size", "font-thicken", "adjust-cell-height"]),
            ("Cursor", ["cursor-style", "cursor-style-blink", "cursor-opacity"]),
        ]
        case .window: [
            ("Size", ["window-width", "window-height", "window-padding-x", "window-padding-y"]),
            ("Behaviour", ["macos-titlebar-style", "window-save-state", "fullscreen", "window-inherit-working-directory"]),
        ]
        case .tabs: [("Tabs", ["window-new-tab-position"])]
        case .terminal: [
            ("Shell", ["shell-integration", "scrollback-limit-lines", "scrollback-limit-bytes", "confirm-close-surface"]),
            ("Clipboard", ["copy-on-select", "clipboard-read", "clipboard-write", "clipboard-paste-protection"]),
            ("Mouse", ["mouse-hide-while-typing", "focus-follows-mouse", "mouse-scroll-multiplier"]),
        ]
        case .notifications: [
            ("Notifications", ["desktop-notifications", "notify-on-command-finish", "notify-on-command-finish-action"]),
            ("Bell", ["bell-features"]),
        ]
        case .keyboard, .all, .about: []
        }
    }
}

/// The settings tab: an ordinary tab with this drawn over its idle terminal.
@MainActor
enum BooSettingsTab {
    /// Says it is at a prompt, so closing it or quitting does not ask about a running process.
    private static let idle = #"/bin/sh -c 'stty -echo; printf "\033]133;A\007"; exec cat >/dev/null'"#

    static func show(_ section: BooSettingsSection? = nil) {
        let store = BooSettingsStore.shared
        if let section { store.section = section }
        store.load()

        if let open = TerminalController.all.first(where: { $0.booSettings }) {
            open.window?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        guard let boo = (NSApp.delegate as? AppDelegate)?.boo else { return }
        var config = Boo.SurfaceConfiguration()
        config.command = idle
        let parent = TerminalController.preferredParent?.window
        guard let controller = TerminalController.newTab(boo, from: parent, withBaseConfig: config) else { return }
        controller.surfaceTree.forEach { $0.booSettings = true }
        controller.titleOverride = "Settings"
        store.tabs += 1
    }
}

struct BooSettingsPage: View {
    /// Observed so that the page follows the colors as they are changed.
    @ObservedObject var boo: Boo.App
    @ObservedObject private var store = BooSettingsStore.shared
    @State private var search = ""

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Color.primary.opacity(0.1).frame(width: 1)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) { content }
                    .frame(maxWidth: 620, alignment: .leading)
                    .padding(24)
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // The hidden terminal paints nothing, so the page paints the terminal's background itself.
        .background(boo.config.backgroundColor.opacity(boo.config.backgroundOpacity))
        .environment(\.colorScheme, NSColor(boo.config.backgroundColor).isLightColor ? .light : .dark)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 2) {
            TextField("Search", text: $search)
                .textFieldStyle(.roundedBorder)
                .padding(.bottom, 8)
            ForEach(BooSettingsSection.allCases) { section in
                Button {
                    search = ""
                    store.section = section
                } label: {
                    Text(section.rawValue)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 5)
                            .fill(Color.accentColor.opacity(search.isEmpty && store.section == section ? 0.7 : 0)))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer()
            Button {
                (NSApp.delegate as? AppDelegate)?.boo.openConfigFile()
            } label: {
                Label("Open settings file", systemImage: "chevron.left.forwardslash.chevron.right")
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(12)
        .frame(width: 200)
    }

    @ViewBuilder private var content: some View {
        if !search.isEmpty {
            heading("Results")
            rows(store.options.filter { $0.key.localizedCaseInsensitiveContains(search.replacingOccurrences(of: " ", with: "-")) || $0.help.localizedCaseInsensitiveContains(search) }.map(\.key))
        } else {
            switch store.section {
            case .keyboard: BooKeyboardSettings()
            case .all:
                heading("All settings")
                rows(store.options.map(\.key))
            case .about: about
            default:
                if store.section == .tabs { BooSidebarSettings() }
                ForEach(store.section.groups, id: \.title) { group in
                    heading(group.title)
                    rows(group.keys)
                    Divider()
                }
            }
        }
    }

    private func heading(_ title: String) -> some View {
        Text(title).font(.title2.weight(.semibold))
    }

    private func rows(_ keys: [String]) -> some View {
        LazyVStack(alignment: .leading, spacing: 14) {
            ForEach(keys.compactMap(store.option)) { BooSettingRow(option: $0) }
        }
    }

    private var about: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading("Boo")
            Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
            Link("github.com/haqaliz/boo", destination: URL(string: "https://github.com/haqaliz/boo")!)
        }
    }
}

struct BooSettingRow: View {
    let option: BooOption

    @ObservedObject private var store = BooSettingsStore.shared

    private static let sliders: [String: (range: ClosedRange<Double>, step: Double)] = [
        "background-opacity": (0.2...1, 0.05), "background-blur": (0...40, 1), "font-size": (8...32, 1),
    ]

    /// Where the help text does not list the values in a form that can be read.
    static let menus = [
        "macos-icon": ["official", "blueprint", "chalkboard", "microchip", "glass", "holographic", "paper", "retro", "xray"],
        "macos-titlebar-style": ["native", "transparent", "tabs", "hidden"],
        "window-save-state": ["default", "never", "always"],
        "fullscreen": ["false", "true", "non-native", "non-native-visible-menu", "non-native-padded-notch"],
        "cursor-style-blink": ["", "true", "false"],
        "shell-integration": ["detect", "none", "bash", "elvish", "fish", "nushell", "zsh"],
        "clipboard-write": ["allow", "ask", "deny"],
        "confirm-close-surface": ["true", "false", "always"],
        "notify-on-command-finish": ["never", "unfocused", "always"],
    ]

    private var key: String { option.key }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .center) {
                Text(key.replacingOccurrences(of: "-", with: " ").capitalized(with: nil)
                    .replacingOccurrences(of: "Macos", with: "macOS"))
                    .fixedSize()
                if store.isSet(key) && !store.isList(key) {
                    Button("Reset") { store.set(key, nil) }.buttonStyle(.link).font(.caption).fixedSize()
                }
                Spacer(minLength: 8)
                control
            }
            Text(summary).font(.caption).foregroundStyle(.secondary).lineLimit(2).help(option.help)
            if let note { Text(note).font(.caption).foregroundStyle(.orange) }
            if key == "theme" && overridden && store.isSet("theme") {
                Button("Use the theme's colors") { store.set("theme", store.value("theme")) }
            }
            if let error = store.errors[key] { Text(error).font(.caption).foregroundStyle(.red) }
        }
    }

    /// The first paragraph of the help text; the rest is in the tooltip.
    private var summary: String {
        let first = option.help.components(separatedBy: "\n\n")[0].replacingOccurrences(of: "\n", with: " ")
        return first.components(separatedBy: " Valid values")[0]
    }

    private var overridden: Bool {
        ["background", "foreground", "cursor-color", "palette"].contains(where: store.isSet)
    }

    private var note: String? {
        if key == "theme" && overridden {
            return "Colors set in your settings file override the theme."
        }
        return option.help.localizedCaseInsensitiveContains("restart") ? "May need a restart of Boo." : nil
    }

    @ViewBuilder private var control: some View {
        if store.isList(key) {
            Text("Edit in the settings file").font(.caption).foregroundStyle(.secondary)
        } else if let slider = Self.sliders[key] {
            BooSlider(value: Double(store.value(key)) ?? slider.range.lowerBound, range: slider.range, step: slider.step) {
                store.set(key, String(format: "%g", $0))
            }
        } else if let choices = Self.menus[key] {
            menu(choices)
        } else if key == "theme" {
            menu([""] + store.themes)
        } else if key == "font-family" {
            menu([""] + store.fonts)
        } else if ["true", "false"].contains(option.defaultValue) {
            Toggle("", isOn: .init(get: { store.value(key) == "true" }, set: { store.set(key, String($0)) }))
                .toggleStyle(.switch)
                .labelsHidden()
        } else if option.choices.count > 1 && (option.defaultValue.isEmpty || option.choices.contains(option.defaultValue)) {
            menu(option.choices)
        } else {
            BooTextSetting(value: store.value(key)) { store.set(key, $0.isEmpty ? nil : $0) }
        }
    }

    private func menu(_ choices: [String]) -> some View {
        let current = store.value(key)
        let all = (choices.contains(current) ? [] : [current]) + choices
        return Picker("", selection: .init(get: { current }, set: { store.set(key, $0.isEmpty ? nil : $0) })) {
            ForEach(all, id: \.self) { Text($0.isEmpty ? "Default" : $0).tag($0) }
        }
        .labelsHidden()
        .frame(width: 180)
    }
}

/// Saves when the knob is let go, not at every step of a drag.
private struct BooSlider: View {
    let value: Double
    let range: ClosedRange<Double>
    let step: Double
    let commit: (Double) -> Void

    @State private var dragged: Double?

    var body: some View {
        HStack(alignment: .center) {
            Text(String(format: "%g", dragged ?? value))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 40, alignment: .trailing)
            Slider(value: .init(get: { dragged ?? value }, set: { dragged = ($0 / step).rounded() * step }), in: range) { editing in
                guard !editing, let new = dragged else { return }
                commit(new)
                dragged = nil
            }
            .frame(width: 104)
        }
    }
}

/// Saves on Return or when the field is left.
private struct BooTextSetting: View {
    let value: String
    let commit: (String) -> Void

    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField("Default", text: $text)
            .textFieldStyle(.roundedBorder)
            .frame(width: 180)
            .focused($focused)
            .onAppear { text = value }
            .onChange(of: value) { text = $0 }
            .onSubmit { commit(text) }
            .onChange(of: focused) { if !$0 && text != value { commit(text) } }
    }
}

/// Boo's own sidebar settings, which live in its preferences, not in the config file.
private struct BooSidebarSettings: View {
    @AppStorage(BooTabs.verticalKey, store: .boo) private var vertical = false
    @AppStorage(BooPaneSession.restoreKey, store: .boo) private var restoreScrollback = true

    var body: some View {
        Text("Sidebar").font(.title2.weight(.semibold))
        Toggle("Vertical tabs", isOn: $vertical)
            .onChange(of: vertical) { _ in BooTabs.apply() }
        Toggle("Restore scrollback after quit", isOn: $restoreScrollback)
        BooViewOptionsPanel()
        Divider()
    }
}

private struct BooKeyboardSettings: View {
    @ObservedObject private var store = BooSettingsStore.shared
    @State private var search = ""

    var body: some View {
        Text("Keyboard shortcuts").font(.title2.weight(.semibold))
        Text("Type a shortcut like super+shift+d (super is ⌘) and press Return.")
            .font(.caption).foregroundStyle(.secondary)
        TextField("Search actions or shortcuts", text: $search).textFieldStyle(.roundedBorder)
        LazyVStack(alignment: .leading, spacing: 8) {
            ForEach(store.bindings.filter { search.isEmpty || $0.id.localizedCaseInsensitiveContains(search) }) { binding in
                VStack(alignment: .leading) {
                    HStack {
                        Text(binding.action.replacingOccurrences(of: "_", with: " ")).fixedSize()
                        Spacer()
                        BooTextSetting(value: binding.trigger) { store.rebind(binding, to: $0) }
                    }
                    if let error = store.errors[binding.id] { Text(error).font(.caption).foregroundStyle(.red) }
                }
            }
        }
    }
}
#endif
