#if os(macOS)
import SwiftUI

/// The sidebar's "view options" settings, stored in user defaults.
enum BooViewOptions {
    enum Unit: String, CaseIterable { case panes, tabs }
    /// In tabs view: a row shows the tab's focused split, or sums up all of them.
    enum TabItem: String, CaseIterable { case focused, summary }
    enum Density: String, CaseIterable { case compact, expanded }
    enum TitleSource: String, CaseIterable { case command, directory, branch }
    enum Metadata: String, CaseIterable { case branch, directory }

    static let unitKey = "BooViewUnit"
    static let tabItemKey = "BooViewTabItem"
    static let densityKey = "BooViewDensity"
    static let titleKey = "BooViewTitle"
    static let metadataKey = "BooViewMetadata"
    static let hoverKey = "BooViewHoverDetails"
    static let pullRequestKey = "BooViewPullRequest"
    static let diffKey = "BooViewDiffStats"
}

struct BooViewOptionsPanel: View {
    @AppStorage(BooViewOptions.unitKey, store: .ghostty) private var unit = BooViewOptions.Unit.tabs
    @AppStorage(BooViewOptions.tabItemKey, store: .ghostty) private var tabItem = BooViewOptions.TabItem.focused
    @AppStorage(BooViewOptions.densityKey, store: .ghostty) private var density = BooViewOptions.Density.compact
    @AppStorage(BooViewOptions.titleKey, store: .ghostty) private var title = BooViewOptions.TitleSource.command
    @AppStorage(BooViewOptions.metadataKey, store: .ghostty) private var metadata = BooViewOptions.Metadata.branch
    @AppStorage(BooViewOptions.hoverKey, store: .ghostty) private var hover = true
    @AppStorage(BooViewOptions.pullRequestKey, store: .ghostty) private var pullRequest = true
    @AppStorage(BooViewOptions.diffKey, store: .ghostty) private var diffStats = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            heading("View as")
            segments(BooViewOptions.Unit.allCases, selection: $unit) { value in
                Text(value == .panes ? "Panes" : "Tabs")
            }

            if unit == .tabs {
                Divider()
                heading("Tab item")
                choice("Focused session", tabItem == .focused) { tabItem = .focused }
                choice("Summary", tabItem == .summary) { tabItem = .summary }
            }

            // A summary row has a fixed layout, so the row settings do not apply to it.
            if unit == .panes || tabItem == .focused {
                Divider()
                heading("Density")
                segments(BooViewOptions.Density.allCases, selection: $density) { value in
                    Image(systemName: value == .compact ? "line.3.horizontal" : "square.grid.2x2")
                        .accessibilityLabel(value.rawValue.capitalized)
                }

                Divider()
                heading("Pane title as")
                choice("Command / Conversation", title == .command) { title = .command }
                choice("Working Directory", title == .directory) { title = .directory }
                choice("Branch", title == .branch) { title = .branch }

                // The expanded layout already shows both folder and branch, and has room for badges.
                if density == .expanded {
                    Divider()
                    heading("Show")
                    choice("PR link", pullRequest) { pullRequest.toggle() }
                    choice("Diff stats", diffStats) { diffStats.toggle() }
                } else {
                    Divider()
                    heading("Additional metadata")
                    choice("Branch", metadata == .branch) { metadata = .branch }
                    choice("Working Directory", metadata == .directory) { metadata = .directory }
                }
            }

            Divider()
            choice("Show details on hover", hover) { hover.toggle() }
            choice("Horizontal Tabs  ⇧⌘L", false) { BooTabs.toggle() }
        }
        .font(.system(size: 13))
        .padding(12)
        .frame(width: 230)
    }

    /// A segmented control that fills the panel, which the system picker will not do.
    private func segments<Value: Hashable, Label: View>(
        _ values: [Value], selection: Binding<Value>, @ViewBuilder label: @escaping (Value) -> Label
    ) -> some View {
        HStack(spacing: 0) {
            ForEach(values, id: \.self) { value in
                let on = selection.wrappedValue == value
                Button { selection.wrappedValue = value } label: {
                    label(value)
                        .frame(maxWidth: .infinity, minHeight: 24)
                        .background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(on ? 0.18 : 0)))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 7).fill(Color.primary.opacity(0.08)))
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.system(size: 12)).foregroundStyle(.secondary)
    }

    private func choice(_ label: String, _ on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark").opacity(on ? 1 : 0).frame(width: 14)
                Text(label)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
#endif
