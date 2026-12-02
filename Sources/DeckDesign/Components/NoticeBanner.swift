import AppKit
import DeckLocalization
import SwiftUI

/// Soft status banner (warning / error / info / success). Ported from LaraDeck.
public struct NoticeBanner: View {
    public enum Tone: Sendable {
        case warning, error, info, success

        var icon: String {
            switch self {
            case .warning, .error: "exclamationmark.triangle.fill"
            case .info: "info.circle.fill"
            case .success: "checkmark.circle.fill"
            }
        }

        /// LaraDeck's values on light themes; brighter tints on dark ones for contrast.
        func foreground(dark: Bool) -> Color {
            if dark {
                switch self {
                case .warning: return Color(red: 1.0, green: 0.74, blue: 0.35)
                case .error: return Color(red: 1.0, green: 0.50, blue: 0.48)
                case .info: return Color(red: 0.50, green: 0.75, blue: 1.0)
                case .success: return Color(red: 0.45, green: 0.88, blue: 0.58)
                }
            }
            return switch self {
            case .warning: Color(red: 0.72, green: 0.45, blue: 0.05)
            case .error: Color(red: 0.85, green: 0.2, blue: 0.2)
            case .info: Color(red: 0.15, green: 0.4, blue: 0.75)
            case .success: Color(red: 0.1, green: 0.55, blue: 0.25)
            }
        }

        var background: Color {
            switch self {
            case .warning: Color.orange.opacity(0.16)
            case .error: Color.red.opacity(0.10)
            case .info: Color.blue.opacity(0.12)
            case .success: Color.green.opacity(0.12)
            }
        }

        var border: Color {
            switch self {
            case .warning: Color.orange.opacity(0.40)
            case .error: Color.red.opacity(0.28)
            case .info: Color.blue.opacity(0.30)
            case .success: Color.green.opacity(0.30)
            }
        }
    }

    public let tone: Tone
    public let message: String
    public var onDismiss: (() -> Void)?

    public init(tone: Tone, message: String, onDismiss: (() -> Void)? = nil) {
        self.tone = tone
        self.message = message
        self.onDismiss = onDismiss
    }

    @Environment(\.colorScheme) private var colorScheme

    public var body: some View {
        let foreground = tone.foreground(dark: colorScheme == .dark)
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: tone.icon)
                .foregroundStyle(foreground)
                .padding(.top, 1)
            Text(message)
                .font(.callout)
                .foregroundStyle(foreground)
                .textSelection(.enabled)
                // Flexible width instead of fixedSize(vertical) + Spacer: with long, wrapping
                // messages that combination made SwiftUI's layout never settle (blank window).
                .frame(maxWidth: .infinity, alignment: .leading)
            if let onDismiss {
                Button(action: onDismiss) {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help(tr("Dismiss"))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tone.background, in: RoundedRectangle(cornerRadius: DeckMetrics.controlRadius))
        .overlay {
            RoundedRectangle(cornerRadius: DeckMetrics.controlRadius)
                .strokeBorder(tone.border, lineWidth: 1)
        }
    }
}

/// Secondary path with dotted underline; opens the folder in Finder.
public struct PathLinkButton: View {
    public let path: String
    public var lineLimit: Int

    public init(path: String, lineLimit: Int = 2) {
        self.path = path
        self.lineLimit = lineLimit
    }

    public var body: some View {
        Button {
            NSWorkspace.shared.open(URL(fileURLWithPath: path, isDirectory: true))
        } label: {
            Text(path)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .underline(pattern: .dot)
                .lineLimit(lineLimit)
                .truncationMode(.middle)
                .multilineTextAlignment(.leading)
        }
        .buttonStyle(.plain)
        .help(tr("Open Folder"))
    }
}
