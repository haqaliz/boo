import AppKit

// MARK: Boo Delegate

/// This implements the Boo app delegate protocol which is used by the Boo
/// APIs for app-global information.
extension AppDelegate: Boo.Delegate {
    func booSurface(id: UUID) -> Boo.SurfaceView? {
        for window in NSApp.windows {
            guard let controller = window.windowController as? BaseTerminalController else {
                continue
            }

            for surface in controller.surfaceTree where surface.id == id {
                return surface
            }
        }

        return nil
    }
}
