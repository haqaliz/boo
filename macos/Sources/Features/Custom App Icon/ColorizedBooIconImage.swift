import SwiftUI

extension View {
    /// Returns the boo icon to use for views.
    func booIconImage() -> Image {
        // The chosen icon, which the running application's own only reports after a relaunch.
        if let nsImage = NSApp.applicationIconImage {
            return Image(nsImage: nsImage)
        }

        // Fall back to a static representation
        return Image("AppIconImage")
    }
}
