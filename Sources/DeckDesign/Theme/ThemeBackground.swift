import AppKit
import SwiftUI

/// Window background. Glass themes (Snowflake) draw drifting gradient blobs over a translucent
/// base; flat themes draw their gradient with a slow drifting glow. `tint` pushes the
/// background towards a color (e.g. the project's color). Ported from LaraDeck.
public struct ThemeBackground: View {
    public var tint: Color?
    @State private var phase = false

    public init(tint: Color? = nil) {
        self.tint = tint
    }

    public var body: some View {
        let store = DeckThemeStore.shared
        let theme = store.theme
        Group {
            if theme.glass {
                GlassGradientBackground(theme: theme, tint: tint, animated: store.animatedBackground)
            } else {
                flat(theme, animated: store.animatedBackground)
            }
        }
        .ignoresSafeArea()
    }

    @ViewBuilder private func flat(_ theme: DeckTheme, animated: Bool) -> some View {
        ZStack {
            if theme.isDark {
                LinearGradient(colors: [theme.windowStart, theme.windowEnd], startPoint: .top, endPoint: .bottom)
            } else {
                theme.pageBackground
            }
            if animated && theme.isDark && !theme.monospace {
                RadialGradient(colors: [theme.accent.opacity(0.10), .clear], center: phase ? .topTrailing : .bottomLeading,
                               startRadius: 10, endRadius: 520)
                    .onAppear {
                        withAnimation(.easeInOut(duration: 14).repeatForever(autoreverses: true)) { phase.toggle() }
                    }
            }
            if let tint { tint.opacity(0.14) }
        }
    }
}

/// Four soft blobs drifting slowly over the native window material.
private struct GlassGradientBackground: View {
    let theme: DeckTheme
    let tint: Color?
    let animated: Bool

    var body: some View {
        let ws = NSWorkspace.shared
        let reduceTransparency = ws.accessibilityDisplayShouldReduceTransparency
        let still = !animated || ws.accessibilityDisplayShouldReduceMotion
        let colors = theme.blobs
        ZStack {
            if reduceTransparency {
                theme.isDark ? Color(hex: "#111318") : Color(hex: "#f5f6f8")
            } else {
                VisualEffectBackground()
            }
            TimelineView(.animation(minimumInterval: 1 / 30, paused: still)) { context in
                let t = still ? 0 : context.date.timeIntervalSinceReferenceDate
                Canvas { ctx, size in
                    // A tint takes over two of the four blobs.
                    let blobs: [(Color, Double, Double, Double)] = [
                        (colors[0], 0.20, 0.25, 0.0),
                        (tint ?? colors[1], 0.80, 0.30, 2.1),
                        (colors[2], 0.50, 0.85, 4.2),
                        (tint ?? colors[1], 0.85, 0.85, 1.3),
                    ]
                    let radius = max(size.width, size.height) * 0.65
                    for (color, x, y, phase) in blobs {
                        let cx = size.width * (x + 0.06 * sin(t / 9 + phase))
                        let cy = size.height * (y + 0.06 * cos(t / 11 + phase))
                        let rect = CGRect(x: cx - radius / 2, y: cy - radius / 2, width: radius, height: radius)
                        ctx.fill(
                            Path(ellipseIn: rect),
                            with: .radialGradient(
                                Gradient(colors: [color.opacity(theme.isDark ? 0.5 : 0.6), color.opacity(0)]),
                                center: CGPoint(x: cx, y: cy),
                                startRadius: 0,
                                endRadius: radius / 2
                            )
                        )
                    }
                }
            }
            .blur(radius: 40)
            .opacity(reduceTransparency ? 0.4 : 0.7)
            if let tint {
                LinearGradient(colors: [tint.opacity(0.10), tint.opacity(0.03), .clear], startPoint: .top, endPoint: .bottom)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.8), value: tint)
    }
}

/// Native translucent material behind the window content.
public struct VisualEffectBackground: NSViewRepresentable {
    public var material: NSVisualEffectView.Material
    public var blending: NSVisualEffectView.BlendingMode

    public init(material: NSVisualEffectView.Material = .underWindowBackground,
                blending: NSVisualEffectView.BlendingMode = .behindWindow) {
        self.material = material
        self.blending = blending
    }

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.state = .active
        return view
    }

    public func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.material = material
        view.blendingMode = blending
    }
}
