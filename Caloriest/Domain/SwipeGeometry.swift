import CoreGraphics

nonisolated enum SwipeGeometry {

    enum Release: Equatable {
        case close
        case open
        case delete
    }

    static let openWidth: CGFloat = 84
    static let buttonMargin: CGFloat = 8
    static let buttonAppearsAt: CGFloat = 44
    static let buttonIsOpaqueAt: CGFloat = 71
    static let slop: CGFloat = 10
    static let snap: CGFloat = 17
    static let flickSpeed: CGFloat = 500
    static let sidewaysRatio: CGFloat = 1.5
    static let fullSwipeShare: CGFloat = 0.7
    static let fullSwipeTopSpeed: CGFloat = 2000
    static let fullSwipePull: CGFloat = 0.22
    static let fullSwipeLeavesVisible: CGFloat = 30

    static func travel(from start: CGFloat, to end: CGFloat) -> CGFloat {
        let distance = end - start
        return distance < 0 ? min(0, distance + slop) : max(0, distance - slop)
    }

    static func finger(travel: CGFloat, isOpen: Bool) -> CGFloat {
        min(0, (isOpen ? -openWidth : 0) + travel)
    }

    static func isFullSwipe(finger: CGFloat, width: CGFloat) -> Bool {
        width > 0 && finger <= -width * fullSwipeShare
    }

    static func follow(finger: CGFloat, width: CGFloat) -> CGFloat {
        guard isFullSwipe(finger: finger, width: width) else { return finger }
        let threshold = -width * fullSwipeShare
        return threshold + (finger - threshold) * fullSwipePull
    }

    static func stretch(width: CGFloat) -> CGFloat {
        min(0, fullSwipeLeavesVisible - width * (1 - fullSwipeShare))
    }

    static func release(travel: CGFloat, speed: CGFloat, width: CGFloat, isOpen: Bool) -> Release {
        if speed >= flickSpeed { return .close }
        if isFullSwipe(finger: finger(travel: travel, isOpen: isOpen), width: width) {
            return speed <= -fullSwipeTopSpeed ? .open : .delete
        }
        if speed <= -flickSpeed { return .open }
        return isOpen ? (travel >= snap ? .close : .open) : (travel <= -snap ? .open : .close)
    }

    static func buttonWidth(forOffset offset: CGFloat) -> CGFloat {
        max(openWidth, -offset) - 2 * buttonMargin
    }

    static func buttonScale(forOffset offset: CGFloat) -> CGFloat {
        share(of: -offset, from: buttonAppearsAt, to: openWidth)
    }

    static func buttonOpacity(forOffset offset: CGFloat) -> Double {
        Double(share(of: -offset, from: buttonAppearsAt, to: buttonIsOpaqueAt))
    }

    private static func share(of value: CGFloat, from start: CGFloat, to end: CGFloat) -> CGFloat {
        min(max((value - start) / (end - start), 0), 1)
    }
}
