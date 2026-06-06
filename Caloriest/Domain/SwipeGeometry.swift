import CoreGraphics

nonisolated enum SwipeGeometry {

    static let reveal: CGFloat = 92
    static let snap: CGFloat = 38
    static let rubber: CGFloat = 0.14
    static let over: CGFloat = 14

    static func visibleOffset(
        base: CGFloat,
        drag: CGFloat,
        reveal: CGFloat = SwipeGeometry.reveal,
        rubber: CGFloat = SwipeGeometry.rubber,
        over: CGFloat = SwipeGeometry.over
    ) -> CGFloat {
        var combined = base + drag
        if combined < -reveal {
            let beyond = -reveal - combined
            combined = -reveal - min(over, beyond * rubber)
        }
        return min(0, combined)
    }

    static func reveal(forOffset offset: CGFloat) -> CGFloat {
        max(0, -offset)
    }

    static func actionContentOpacity(
        reveal: CGFloat,
        fullRevealWidth: CGFloat = SwipeGeometry.reveal
    ) -> Double {
        min(1, Double(reveal / (fullRevealWidth * 0.55)))
    }

    static func settlesOpen(drag: CGFloat, snap: CGFloat = SwipeGeometry.snap) -> Bool {
        drag <= -snap
    }
}
