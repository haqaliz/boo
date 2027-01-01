#if os(macOS)
import AppKit
import SwiftUI

/// What a program in a pane is doing. Higher values win when several panes roll up into one row.
enum BooState: Int, Comparable {
    case idle, done, working, failed, waiting

    static func < (lhs: BooState, rhs: BooState) -> Bool { lhs.rawValue < rhs.rawValue }

    var symbol: String? {
        switch self {
        case .idle: nil
        case .done: "checkmark"
        case .working: "ellipsis"
        case .failed: "xmark"
        case .waiting: "exclamationmark"
        }
    }

    var color: Color {
        switch self {
        case .idle: .clear
        case .done: .green
        case .working: .blue
        case .failed: .red
        case .waiting: .orange
        }
    }

    var label: String {
        switch self {
        case .idle: ""
        case .done: "Done"
        case .working: "Working"
        case .failed: "Failed"
        case .waiting: "Waiting for you"
        }
    }
}

/// What the terminal tells us about a pane.
enum BooEvent: Equatable {
    /// An OSC 9;4 progress report that is running, failed, or removed.
    case working, progressFailed, progressEnded
    /// A desktop notification: the program wants attention.
    case notified
    case bell
    /// Shell integration saw a command end.
    case commandFinished(exit: Int, seconds: Double)
    /// The user looked at the pane.
    case seen
}

struct BooPaneActivity: Equatable {
    var state = BooState.idle
    var unread = false
    /// The last command, when it failed: its exit code and how long it ran.
    var failure: String?

    /// `watched` means the user is looking at this pane right now.
    func applying(_ event: BooEvent, watched: Bool) -> BooPaneActivity {
        var next = self
        switch event {
        case .working:
            next.state = .working
            next.failure = nil
        case .progressFailed:
            next.state = .failed
            next.unread = !watched
        case .progressEnded:
            guard state == .working else { break }
            next.state = watched ? .idle : .done
            next.unread = !watched
        case .notified:
            next.state = watched ? .idle : .waiting
            next.unread = !watched
        case .bell:
            next.unread = !watched
            if state == .working && !watched { next.state = .waiting }
        case let .commandFinished(exit, seconds):
            // Exit code -1 means the shell did not say.
            let failed = exit > 0
            next.failure = failed ? "exit \(exit) · \(Self.duration(seconds))" : nil
            // Quick commands are not news unless they belonged to a tracked program.
            guard state != .idle || seconds >= 10 || (failed && !watched) else { break }
            next.state = watched ? .idle : failed ? .failed : .done
            next.unread = !watched
        case .seen:
            next.unread = false
            if state != .working { next.state = .idle }
        }
        return next
    }

    static func duration(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        if total < 60 { return "\(total)s" }
        if total < 3600 { return "\(total / 60)m \(total % 60)s" }
        return "\(total / 3600)h \(total % 3600 / 60)m"
    }
}

/// Activity of every pane, and the list of notifications.
final class BooActivity: ObservableObject {
    static let shared = BooActivity()

    struct Entry: Identifiable {
        let id = UUID()
        let surface: UUID
        let title: String
        /// The branch of the pane's folder, or the folder itself outside a repository.
        let place: String
        let message: String
        let state: BooState
        var isError: Bool { state == .failed }
        let date = Date()
        var unread: Bool
    }

    @Published private(set) var panes: [UUID: BooPaneActivity] = [:]
    @Published private(set) var entries: [Entry] = []

    var unreadCount: Int { entries.filter(\.unread).count }

    /// Records an event from the core. `message` adds a line to the notification list.
    func record(_ event: BooEvent, from surface: Boo.SurfaceView, message: String? = nil) {
        let watched = NSApp.isActive && surface.focused && surface.window?.isKeyWindow == true
        let id = surface.id
        let title = surface.title
        let pwd = surface.pwd
        let place = pwd.flatMap { BooTabs.gitBranch(at: $0) } ?? pwd?.abbreviatedPath ?? ""
        DispatchQueue.main.async {
            let before = self.panes[id] ?? BooPaneActivity()
            let after = before.applying(event, watched: watched)
            if after != before { self.panes[id] = after }
            // A program that finishes by ending its progress sends no notification itself.
            if event == .progressEnded && after.state == .done && before.state != .done {
                Boo.App.showDesktopNotification(surface, title: title, body: "Finished")
            }
            // Commands only make the list when they were news (they left the pane unread).
            var text = message
            if case let .commandFinished(exit, seconds) = event, after.unread, !before.unread {
                text = "\(exit > 0 ? "Command failed" : "Command finished") after \(BooPaneActivity.duration(seconds))"
            }
            if case .progressFailed = event { text = "Reported an error" }
            if event == .progressEnded && after.state == .done && before.state != .done { text = "Task completed." }
            guard let text, !watched else { return }
            self.entries.insert(Entry(surface: id, title: title, place: place, message: text,
                                      state: after.state, unread: true), at: 0)
            self.entries = Array(self.entries.prefix(100))
        }
    }

    func markAllRead() {
        for index in entries.indices { entries[index].unread = false }
    }

    func seen(_ surface: UUID) {
        DispatchQueue.main.async {
            if let pane = self.panes[surface] {
                let after = pane.applying(.seen, watched: true)
                if after != pane { self.panes[surface] = after }
            }
            guard self.entries.contains(where: { $0.surface == surface && $0.unread }) else { return }
            for index in self.entries.indices where self.entries[index].surface == surface {
                self.entries[index].unread = false
            }
        }
    }

    /// The state and unread flag of a row that stands for these panes.
    func summary(of surfaces: [UUID]) -> (state: BooState, unread: Bool, failure: String?) {
        let found = surfaces.compactMap { panes[$0] }
        return (found.map(\.state).max() ?? .idle, found.contains(where: \.unread),
                found.compactMap(\.failure).first)
    }

    static func surface(_ id: UUID) -> Boo.SurfaceView? {
        for window in NSApp.windows {
            guard let controller = window.windowController as? BaseTerminalController else { continue }
            if let found = controller.surfaceTree.first(where: { $0.id == id }) { return found }
        }
        return nil
    }

    func jump(to surface: UUID) {
        guard let view = Self.surface(surface),
              let controller = view.window?.windowController as? BaseTerminalController else { return }
        view.window?.makeKeyAndOrderFront(nil)
        controller.focusSurface(view)
        seen(surface)
    }

    func jumpToLatestUnread() {
        // Panes that have since closed are skipped.
        guard let entry = entries.first(where: { $0.unread && Self.surface($0.surface) != nil }) else {
            NSSound.beep()
            return
        }
        jump(to: entry.surface)
    }
}

/// The inbox button in the title bar.
struct BooNotificationButton: View {
    @ObservedObject private var activity = BooActivity.shared
    @State private var open = false

    var body: some View {
        Button { open.toggle() } label: {
            Image(systemName: "tray")
                .frame(width: 24, height: 20)
                .overlay(alignment: .topTrailing) {
                    if activity.unreadCount > 0 {
                        Circle().fill(Color.red).frame(width: 7, height: 7)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.trailing, 8)
        .padding(.top, 2)
        .help("Notifications (⇧⌘U jumps to unread)")
        .accessibilityLabel("Notifications, \(activity.unreadCount) unread")
        .popover(isPresented: $open, arrowEdge: .bottom) { BooNotificationList(close: { open = false }) }
    }
}

struct BooNotificationList: View {
    enum Filter: String, CaseIterable {
        case all = "All tabs", unread = "Unread", errors = "Errors"

        func includes(_ entry: BooActivity.Entry) -> Bool {
            switch self {
            case .all: true
            case .unread: entry.unread
            case .errors: entry.isError
            }
        }
    }

    var close: () -> Void = {}

    @ObservedObject private var activity = BooActivity.shared
    @State private var filter = Filter.all

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Notifications").font(.system(size: 13, weight: .medium))
                Spacer()
                Button(action: close) { Image(systemName: "xmark") }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close")
            }
            .padding(12)
            Divider()
            HStack(spacing: 6) {
                ForEach(Filter.allCases, id: \.self) { chip($0) }
            }
            .padding(12)
            let shown = activity.entries.filter(filter.includes)
            if shown.isEmpty {
                Text("No notifications").foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 60)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(shown) { entry in
                            Button {
                                close()
                                activity.jump(to: entry.surface)
                            } label: { card(entry) }
                                .buttonStyle(.plain)
                            Divider()
                        }
                    }
                }
                .frame(height: min(CGFloat(shown.count) * 86, 420))
            }
        }
        .frame(width: 400)
        // Closing the inbox is what marks it read, so the dots are visible while it is open.
        .onDisappear { activity.markAllRead() }
    }

    /// A chip is shown for "All tabs" and for filters that have something in them.
    @ViewBuilder
    private func chip(_ option: Filter) -> some View {
        let count = activity.entries.filter(option.includes).count
        if option == .all || count > 0 {
            Button("\(option.rawValue) (\(count))") { filter = option }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(filter == option ? 0.14 : 0.04)))
                .accessibilityAddTraits(filter == option ? .isSelected : [])
        }
    }

    private func card(_ entry: BooActivity.Entry) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "terminal")
                .frame(width: 28, height: 28)
                .background(Circle().fill(Color.primary.opacity(0.1)))
                .overlay(alignment: .bottomTrailing) {
                    if let badge = entry.state.symbol {
                        Image(systemName: badge)
                            .font(.system(size: 7, weight: .black))
                            .foregroundStyle(.white)
                            .frame(width: 12, height: 12)
                            .background(Circle().fill(entry.state.color))
                            .offset(x: 3, y: 2)
                    }
                }
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Label(entry.place, systemImage: "arrow.triangle.branch").lineLimit(1)
                    Spacer()
                    Text(entry.date, format: .relative(presentation: .named))
                }
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                Text(entry.title).font(.system(size: 13, weight: .semibold)).lineLimit(3)
                Text(entry.message).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(2)
            }
        }
        .padding(12)
        .background(entry.unread ? Color.primary.opacity(0.05) : .clear)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityValue(entry.unread ? "Unread" : entry.state.label)
    }
}

/// The ring around a split pane that has something new.
struct BooPaneRing: View {
    let surface: UUID
    let isSplit: Bool

    @ObservedObject private var activity = BooActivity.shared
    @ObservedObject private var store = BooStore.shared

    private var broadcasting: Bool {
        BooActivity.surface(surface)?.window.map { store.broadcasting.contains(ObjectIdentifier($0)) } == true
    }

    var body: some View {
        if isSplit && broadcasting {
            Rectangle().strokeBorder(Color.red, lineWidth: 2).allowsHitTesting(false)
                .accessibilityLabel("Typing goes to all panes")
        } else if isSplit, let pane = activity.panes[surface], pane.unread {
            Rectangle()
                .strokeBorder(pane.state == .idle ? Color.accentColor : pane.state.color, lineWidth: 2)
                .allowsHitTesting(false)
        }
    }
}
#endif
