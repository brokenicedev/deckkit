import DeckLocalization
import SwiftUI

/// Small capsule used for tags next to a title (environment, git branch, framework version):
/// same font, padding and fill, so every tag is the same height. Ported from LaraDeck.
public struct HeaderBadge: View {
    public let title: String
    public let systemImage: String
    public var tint: Color?

    public init(_ title: String, systemImage: String, tint: Color? = nil) {
        self.title = title
        self.systemImage = systemImage
        self.tint = tint
    }

    public var body: some View {
        Label(title, systemImage: systemImage)
            .labelStyle(HeaderBadgeLabelStyle())
            .font(.caption.weight(.medium))
            .foregroundStyle(tint ?? .secondary)
            .lineLimit(1)
            .truncationMode(.middle)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background((tint ?? .secondary).opacity(0.15), in: Capsule())
    }
}

private struct HeaderBadgeLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon
            configuration.title
        }
    }
}

/// Current git branch, as a header tag. `dirty` adds a dot when there are local changes.
public struct GitBranchBadge: View {
    public let branch: String
    public var dirty: Bool

    public init(branch: String, dirty: Bool = false) {
        self.branch = branch
        self.dirty = dirty
    }

    public var body: some View {
        HeaderBadge(dirty ? "\(branch) •" : branch, systemImage: "arrow.triangle.branch")
            .help(dirty ? tr("Current git branch (uncommitted changes)") : tr("Current git branch"))
            .accessibilityLabel(dirty ? tr("Git branch {1}, with uncommitted changes", branch) : tr("Git branch {1}", branch))
    }
}
