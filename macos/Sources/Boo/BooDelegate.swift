import Foundation

extension Boo {
    /// This is a delegate that should be applied to your global app delegate for BooKit
    /// to perform app-global operations.
    protocol Delegate {
        /// Look up a surface within the application by ID.
        func booSurface(id: UUID) -> SurfaceView?
    }
}
