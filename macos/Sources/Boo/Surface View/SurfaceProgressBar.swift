import SwiftUI

/// The progress bar to show a surface progress report. We implement this from scratch because the
/// standard ProgressView is broken on macOS 26 and this is simple anyways and gives us a ton of
/// control.
struct SurfaceProgressBar: View {
    let report: Boo.Action.ProgressReport

    /// The icon's colors, softened so the bar glows without shouting.
    private static let iconColors = LinearGradient(
        colors: [0x6FD3E3, 0x86A8EE, 0xAE98E4, 0xDC9DCB, 0xEDB491].map { hex in
            Color(red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
        },
        startPoint: .leading, endPoint: .trailing)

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
    @State private var position: CGFloat = 0

    private let barWidthRatio: CGFloat = 0.25

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(style)
                    .opacity(0.2)

                GlowingFill(style: style)
                    .frame(
                        width: geometry.size.width * barWidthRatio,
                        height: geometry.size.height
                    )
                    .offset(x: position * (geometry.size.width * (1 - barWidthRatio)))
            }
        }
        .onAppear {
            withAnimation(
                .easeInOut(duration: 1.2)
                .repeatForever(autoreverses: true)
            ) {
                position = 1
            }
        }
        .onDisappear {
            position = 0
        }
    }
}

