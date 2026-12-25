import SwiftUI

struct CenteredTitleLayout: Layout {

    let gap: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let width = proposal.width ?? sizes.reduce(0) { $0 + $1.width } + gap * 2
        return CGSize(width: width, height: proposal.height ?? sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        guard subviews.count >= 3 else { return }
        let last = subviews.count - 1
        let leading = subviews[0].sizeThatFits(.unspecified)
        let trailing = subviews[last].sizeThatFits(.unspecified)
        let room = Self.room(in: bounds, leading: leading.width, trailing: trailing.width, gap: gap)
        subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading, proposal: .unspecified)
        subviews[last].place(at: CGPoint(x: bounds.maxX, y: bounds.midY), anchor: .trailing, proposal: .unspecified)
        let proposal = ProposedViewSize(width: room.width, height: bounds.height)
        for title in subviews[1..<last] {
            let width = title.sizeThatFits(proposal).width
            title.place(
                at: CGPoint(x: Self.titleCenter(in: bounds, room: room, titleWidth: width), y: bounds.midY),
                anchor: .center,
                proposal: proposal
            )
        }
    }

    static func room(in bounds: CGRect, leading: CGFloat, trailing: CGFloat, gap: CGFloat) -> CGRect {
        let minX = bounds.minX + leading + gap
        let maxX = max(minX, bounds.maxX - trailing - gap)
        return CGRect(x: minX, y: bounds.minY, width: maxX - minX, height: bounds.height)
    }

    static func titleCenter(in bounds: CGRect, room: CGRect, titleWidth: CGFloat) -> CGFloat {
        let half = min(titleWidth, room.width) / 2
        return min(max(bounds.midX, room.minX + half), room.maxX - half)
    }
}
