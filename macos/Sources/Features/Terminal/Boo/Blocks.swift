#if os(macOS)
import AppKit
import SwiftUI
import BooKit

/// Actions on a command and its output, using the shell integration's prompt marks.
enum BooBlocks {
    static func lastOutput(of view: Boo.SurfaceView, select: Bool = false) -> String? {
        read(view) { boo_surface_read_last_output($0, select, $1) }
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

/// Keeps the command in sight while its output is being read further down.
struct BooStickyHeader: View {
    let surface: Boo.SurfaceView

    @State private var command: String?

    var body: some View {
        VStack(spacing: 0) {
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
            Spacer(minLength: 0)
        }
        .allowsHitTesting(false)
        .onReceive(NotificationCenter.default.publisher(for: .booDidUpdateScrollbar, object: surface)) { note in
            guard let bar = note.userInfo?[Notification.Name.ScrollbarKey] as? Boo.Action.Scrollbar else { return }
            // Only while scrolled back; at the bottom the prompt is where you are typing.
            let scrolledBack = bar.offset + bar.len < bar.total
            command = scrolledBack ? BooBlocks.hiddenCommand(of: surface)?
                .trimmingCharacters(in: .whitespacesAndNewlines) : nil
        }
    }
}
#endif
