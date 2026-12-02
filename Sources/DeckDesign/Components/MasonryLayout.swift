import SwiftUI

/// Columns of cards with different heights, without gaps: each card goes into the shortest
/// column (in order). The number of columns follows the width (`minColumnWidth`).
public struct MasonryLayout: Layout {
    public var minColumnWidth: CGFloat
    public var spacing: CGFloat

    public init(minColumnWidth: CGFloat = 360, spacing: CGFloat = DeckMetrics.spacingXL) {
        self.minColumnWidth = minColumnWidth
        self.spacing = spacing
    }

    private func columns(for width: CGFloat) -> (count: Int, width: CGFloat) {
        let count = max(1, Int((width + spacing) / (minColumnWidth + spacing)))
        return (count, (width - spacing * CGFloat(count - 1)) / CGFloat(count))
    }

    private func place(_ subviews: Subviews, width: CGFloat) -> (frames: [CGRect], height: CGFloat) {
        let (count, columnWidth) = columns(for: width)
        var heights = Array(repeating: CGFloat(0), count: count)
        var frames: [CGRect] = []
        for view in subviews {
            let column = heights.indices.min { heights[$0] < heights[$1] } ?? 0
            let size = view.sizeThatFits(ProposedViewSize(width: columnWidth, height: nil))
            let y = heights[column] == 0 ? 0 : heights[column] + spacing
            frames.append(CGRect(x: CGFloat(column) * (columnWidth + spacing), y: y, width: columnWidth, height: size.height))
            heights[column] = y + size.height
        }
        return (frames, heights.max() ?? 0)
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? minColumnWidth
        return CGSize(width: width, height: place(subviews, width: width).height)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (frames, _) = place(subviews, width: bounds.width)
        for (view, frame) in zip(subviews, frames) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                       proposal: ProposedViewSize(width: frame.width, height: frame.height))
        }
    }
}
