import CoreGraphics

nonisolated struct RowSwipe: Equatable {

    var width: CGFloat = 0
    private(set) var isOpen = false
    private(set) var isStretched = false
    private(set) var crossings = 0
    private(set) var stretch: CGFloat = 0
    private var travel: CGFloat = 0

    var follow: CGFloat {
        SwipeGeometry.follow(finger: finger, width: width)
    }

    var offset: CGFloat {
        follow + stretch
    }

    private var isAtFullSwipe: Bool {
        SwipeGeometry.isFullSwipe(finger: finger, width: width)
    }

    private var finger: CGFloat {
        SwipeGeometry.finger(travel: travel, isOpen: isOpen)
    }

    mutating func follow(_ travel: CGFloat) {
        self.travel = travel
        guard isAtFullSwipe != isStretched else { return }
        isStretched.toggle()
        stretch = isStretched ? SwipeGeometry.stretch(width: width) : 0
        crossings += 1
    }

    @discardableResult
    mutating func settle(at travel: CGFloat, speed: CGFloat = 0) -> SwipeGeometry.Release {
        let release = SwipeGeometry.release(travel: travel, speed: speed, width: width, isOpen: isOpen)
        switch release {
        case .close:
            close()
        case .open:
            close()
            isOpen = true
        case .delete:
            leave()
        }
        return release
    }

    mutating func leave() {
        isOpen = false
        isStretched = true
        travel = -width * SwipeGeometry.fullSwipeShare
        stretch = SwipeGeometry.stretch(width: width)
    }

    mutating func close() {
        isOpen = false
        isStretched = false
        stretch = 0
        travel = 0
    }
}
