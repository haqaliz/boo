import SwiftUI

/// The progress bar to show a surface progress report. We implement this from scratch because the
/// standard ProgressView is broken on macOS 26 and this is simple anyways and gives us a ton of
/// control.
struct SurfaceProgressBar: View {
    let report: Boo.Action.ProgressReport

    /// The icon's colors, softened so the bar glows without shouting.
    private static let iconColors = LinearGradient(
        colors: [
            rgb(0x6F, 0xCB, 0xEB), rgb(0x5F, 0xA8, 0xF0), rgb(0x5C, 0x86, 0xEA),
            rgb(0x7F, 0x93, 0xF2), rgb(0xA9, 0xC6, 0xFA),
        ],
        startPoint: .leading, endPoint: .trailing)

    private static func rgb(_ red: Double, _ green: Double, _ blue: Double) -> Color {
        Color(red: red / 255, green: green / 255, blue: blue / 255)
    }

    /// Errors and pauses keep their own color so that they stand out.
    private var style: AnyShapeStyle {
        switch report.state {
        case .error: return AnyShapeStyle(Color.red)
        case .pause: return AnyShapeStyle(Color.orange)
        default: return AnyShapeStyle(Self.iconColors)
        }
    }

    private var progress: UInt8? {
        // If we have an explicit progress use that.
        if let v = report.progress { return v }

        // Otherwise, if we're in the pause state, we act as if we're at 100%.
        if report.state == .pause { return 100 }

        return nil
    }

    private var accessibilityLabel: String {
        switch report.state {
        case .error: return "Terminal progress - Error"
        case .pause: return "Terminal progress - Paused"
        case .indeterminate: return "Terminal progress - In progress"
        default: return "Terminal progress"
        }
    }

    private var accessibilityValue: String {
        if let progress {
            return "\(progress) percent complete"
        } else {
            switch report.state {
            case .error: return "Operation failed"
            case .pause: return "Operation paused at completion"
            case .indeterminate: return "Operation in progress"
            default: return "Indeterminate progress"
            }
        }
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                if let progress {
                    // Determinate progress bar with specific percentage
                    GlowingFill(style: style)
                        .frame(
                            width: geometry.size.width * CGFloat(progress) / 100,
                            height: geometry.size.height
                        )
                        .animation(.easeInOut(duration: 0.2), value: progress)
                } else {
                    // Indeterminate states without specific progress - all use bouncing animation
                    BouncingProgressBar(style: style)
                }
            }
        }
        // Not clipped: the glow reaches a little beyond the bar.
        .frame(height: 2)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityValue(accessibilityValue)
    }
}

private struct GlowingFill: View {
    let style: AnyShapeStyle

    var body: some View {
        Rectangle()
            .fill(style)
            .background(Rectangle().fill(style).blur(radius: 3).opacity(0.7))
    }
}

/// Bouncing progress bar for indeterminate states
private struct BouncingProgressBar: View {
    let style: AnyShapeStyle

    private let barWidthRatio: CGFloat = 0.25

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(style)
                    .opacity(0.2)

                // Placed from the clock, not with a repeating animation: that one keeps the
                // positions of an old layout, and the bar ran under the sidebar.
                TimelineView(.animation) { timeline in
                    let seconds = timeline.date.timeIntervalSinceReferenceDate
                    let position = (1 - cos(seconds * .pi / 1.2)) / 2

                    GlowingFill(style: style)
                        .frame(
                            width: geometry.size.width * barWidthRatio,
                            height: geometry.size.height
                        )
                        .offset(x: position * (geometry.size.width * (1 - barWidthRatio)))
                }
            }
        }
    }
}

