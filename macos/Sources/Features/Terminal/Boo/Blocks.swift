#if os(macOS)
import AppKit
import SwiftUI
import BooKit

/// Actions on a command and its output, using the shell integration's prompt marks.
enum BooBlocks {
    /// The output of the nth newest command, 0 being the last.
    static func output(of view: Boo.SurfaceView, _ n: Int = 0, select: Bool = false) -> String? {
        read(view) { boo_surface_read_output($0, n, select, $1) }
    }

    /// Commands that printed something, newest first.
    static func recentCommands(of view: Boo.SurfaceView, limit: Int = 100) -> [(command: String, failed: Bool)] {
        var found: [(String, Bool)] = []
        while found.count < limit {
            var failed = false
            guard let command = read(view, { boo_surface_read_command($0, found.count, &failed, $1) }) else { break }
            found.append((command.trimmingCharacters(in: .whitespacesAndNewlines), failed))
        }
        return found
    }

    static func hiddenCommand(of view: Boo.SurfaceView) -> String? {
        read(view) { boo_surface_read_hidden_command($0, $1) }
    }

    private static func read(_ view: Boo.SurfaceView,
                             _ call: (boo_surface_t, UnsafeMutablePointer<boo_text_s>) -> Bool) -> String? {
        guard let surface = view.surface else { return nil }
        var text = boo_text_s()
        guard call(surface, &text) else { return nil }
        defer { boo_surface_free_text(surface, &text) }
        return String(cString: text.text)
    }

    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

/// The last command's output as a filterable list; choosing a line copies it.
struct BooOutputFilter: View {
    let lines: [String]
    @Binding var isPresented: Bool

    var body: some View {
        CommandPaletteView(isPresented: $isPresented,
                           options: lines.map { line in CommandOption(title: line) { BooBlocks.copy(line) } },
                           placeholder: "Filter the last output, Return copies a line…")
            .frame(maxWidth: 720)
            .shadow(radius: 24)
            .padding(.top, 48)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// Non-empty lines, newest kept when the output is huge.
    static func lines(_ output: String) -> [String] {
        Array(output.split(whereSeparator: \.isNewline).map(String.init)
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            .suffix(2000))
    }
}

/// Every recent command of a pane; choosing one copies its output.
struct BooCommandHistory: View {
    let surface: Boo.SurfaceView
    @Binding var isPresented: Bool

    var body: some View {
        let commands = BooBlocks.recentCommands(of: surface)
        CommandPaletteView(
            isPresented: $isPresented,
            options: commands.enumerated().map { index, entry in
                CommandOption(title: entry.command.isEmpty ? "(command)" : entry.command,
                              leadingIcon: entry.failed ? "xmark.circle.fill" : "terminal") {
                    if let output = BooBlocks.output(of: surface, index) { BooBlocks.copy(output) }
                }
            },
            placeholder: "Recent commands, Return copies the output…")
            .frame(maxWidth: 720)
            .shadow(radius: 24)
            .padding(.top, 48)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// Keeps the command in sight while its output is being read further down, and marks the
/// prompts of failed commands with a red bar.
struct BooStickyHeader: View {
    @ObservedObject var surface: Boo.SurfaceView

    @State private var command: String?
    @State private var failed: [UInt32] = []

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(failed, id: \.self) { row in
                // shortcut: assumes the default top padding of 2pt; read it from the config
                // if the mark sits off the line for someone.
                Rectangle()
                    .fill(Color.red.opacity(0.8))
                    .frame(width: 2, height: surface.cellSize.height)
                    .offset(y: 2 + CGFloat(row) * surface.cellSize.height)
                    .accessibilityLabel("Failed command")
            }
            if let command {
                Text(command)
                    .font(.system(size: 12, design: .monospaced))
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.regularMaterial)
                    .accessibilityLabel("Command: \(command)")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
        .onReceive(NotificationCenter.default.publisher(for: .booDidUpdateScrollbar, object: surface)) { note in
            guard let bar = note.userInfo?[Notification.Name.ScrollbarKey] as? Boo.Action.Scrollbar else { return }
            // Only while scrolled back; at the bottom the prompt is where you are typing.
            let scrolledBack = bar.offset + bar.len < bar.total
            command = scrolledBack ? BooBlocks.hiddenCommand(of: surface)?
                .trimmingCharacters(in: .whitespacesAndNewlines) : nil
            mark()
        }
        // A command that ends without scrolling anything changes no scrollbar.
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in mark() }
    }

    private func mark() {
        guard let handle = surface.surface else { return }
        var rows = [UInt32](repeating: 0, count: 200)
        let count = boo_surface_failed_rows(handle, &rows, rows.count)
        let next = Array(rows.prefix(count))
        if next != failed { failed = next }
    }
}
#endif
