#if os(macOS)
import AppKit
import SwiftUI

/// Boo's own settings in one window. The terminal itself is configured in its config file.
struct BooSettingsView: View {
    @AppStorage(BooTabs.verticalKey, store: .boo) private var vertical = false
    @AppStorage(BooPaneSession.restoreKey, store: .boo) private var restoreScrollback = true

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle("Vertical tabs", isOn: $vertical)
            Toggle("Restore scrollback after quit", isOn: $restoreScrollback)
            Divider()
            BooViewOptionsPanel()
        }
        .padding(16)
        .fixedSize()
        .onChange(of: vertical) { _ in BooTabs.apply() }
    }

    private static var window: NSWindow?

    static func show() {
        let window = window ?? {
            let new = NSWindow(contentViewController: NSHostingController(rootView: BooSettingsView()))
            new.title = "Sidebar Settings"
            new.styleMask = [.titled, .closable]
            new.isReleasedWhenClosed = false
            new.center()
            return new
        }()
        self.window = window
        window.makeKeyAndOrderFront(nil)
    }
}
#endif
