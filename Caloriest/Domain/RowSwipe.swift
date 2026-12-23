import CoreGraphics

nonisolated struct RowSwipe: Equatable {

    private(set) var isOpen = false
    private var translation: CGFloat = 0

    var offset: CGFloat {
        SwipeGeometry.visibleOffset(base: isOpen ? -SwipeGeometry.reveal : 0, drag: translation)
    }

    mutating func follow(_ translation: CGFloat) {
        self.translation = translation
    }

    mutating func settle(at translation: CGFloat) {
        follow(translation)
        isOpen = SwipeGeometry.settlesOpen(drag: offset)
        self.translation = 0
    }

    mutating func close() {
        self = RowSwipe()
    }
}
