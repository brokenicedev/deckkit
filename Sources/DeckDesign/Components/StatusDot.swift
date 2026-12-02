import SwiftUI

/// Small colored status dot, optionally pulsing for active states. Ported from LaraDeck's
/// `StatusDotView`.
public struct StatusDot: View {
    public let color: Color
    public var size: CGFloat
    public var pulsing: Bool
    /// A white ring around the dot, where it needs to stand out (e.g. the sidebar).
    public var showsBorder: Bool

    public init(color: Color, size: CGFloat = 8, pulsing: Bool = false, showsBorder: Bool = false) {
        self.color = color
        self.size = size
        self.pulsing = pulsing
        self.showsBorder = showsBorder
    }

    public var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .overlay {
                if showsBorder {
                    Circle().strokeBorder(.white, lineWidth: 1.5)
                }
            }
            .shadow(color: pulsing ? color.opacity(0.65) : .clear, radius: pulsing ? 3 : 0)
            .background {
                if pulsing {
                    StatusDotPulseEffect(color: color, size: size)
                }
            }
    }
}

/// Soft breathing glow + expanding ring for active status dots.
private struct StatusDotPulseEffect: View {
    let color: Color
    let size: CGFloat

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { timeline in
            let seconds = timeline.date.timeIntervalSinceReferenceDate
            let breathe = (sin(seconds * 2.4) + 1) / 2
            let ping = seconds.truncatingRemainder(dividingBy: 1.5) / 1.5

            ZStack {
                Circle()
                    .stroke(color.opacity(0.5 * (1 - ping)), lineWidth: 1)
                    .frame(width: size, height: size)
                    .scaleEffect(1 + ping * 1.35)

                Circle()
                    .fill(color.opacity(0.12 + breathe * 0.22))
                    .frame(width: size * (1.45 + breathe * 0.35), height: size * (1.45 + breathe * 0.35))
                    .blur(radius: 1.5)
            }
        }
        .allowsHitTesting(false)
    }
}
