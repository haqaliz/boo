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
        let message: String
        let isError: Bool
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
            guard let text, !watched else { return }
            self.entries.insert(Entry(surface: id, title: title, message: text,
                                      isError: after.state == .failed, unread: true), at: 0)
            self.entries = Array(self.entries.prefix(100))
        }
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

/// The notification list behind the sidebar's bell button.
struct BooNotificationList: View {
    enum Filter: String, CaseIterable { case all = "All", unread = "Unread", errors = "Errors" }

    @ObservedObject private var activity = BooActivity.shared
    @State private var filter = Filter.all

    private var shown: [BooActivity.Entry] {
        activity.entries.filter {
            switch filter {
            case .all: true
            case .unread: $0.unread
            case .errors: $0.isError
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("Filter", selection: $filter) {
                ForEach(Filter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            if shown.isEmpty {
                Text("Nothing here").foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 60)
            } else {
                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(shown) { entry in
                            Button { activity.jump(to: entry.surface) } label: { line(entry) }
                                .buttonStyle(.plain)
                        }
                    }
                }
                .frame(maxHeight: 320)
            }
        }
        .padding(12)
        .frame(width: 300)
    }

    private func line(_ entry: BooActivity.Entry) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(entry.isError ? Color.red : entry.unread ? Color.accentColor : .clear)
                .frame(width: 7, height: 7)
                .padding(.top, 5)
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.title).lineLimit(1)
                Text(entry.message).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer(minLength: 0)
            Text(entry.date, style: .time).font(.system(size: 11)).foregroundStyle(.secondary)
        }
        .padding(6)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityValue(entry.unread ? "Unread" : "")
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
