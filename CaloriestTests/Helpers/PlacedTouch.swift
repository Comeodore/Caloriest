import UIKit

final class PlacedTouch: UITouch {

    var pointInWindow: CGPoint = .zero

    override func location(in view: UIView?) -> CGPoint {
        view?.convert(pointInWindow, from: nil) ?? pointInWindow
    }
}
