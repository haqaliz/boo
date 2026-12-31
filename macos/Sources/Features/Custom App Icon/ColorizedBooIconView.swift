import SwiftUI
import Cocoa

// For testing.
struct ColorizedBooIconView: View {
    var body: some View {
        Image(nsImage: ColorizedBooIcon(
            screenColors: [.purple, .blue],
            ghostColor: .yellow,
            frame: .aluminum
        ).makeImage(in: .main)!)
    }
}
