import AppKit

extension Notification.Name {
    /// Distributed Notification for DockTilePlugin to update icon
    ///
    /// Boo -> DockTilePlugin
    static let booIconDidChange = Notification.Name("ca.aliz.boo.iconDidChange")
}
