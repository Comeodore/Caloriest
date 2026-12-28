import UIKit

extension UIFont {

    private static let caretRoom: CGFloat = 4

    func width(of text: String, kerning: CGFloat = 0) -> CGFloat {
        ceil((text as NSString).size(withAttributes: [.font: self, .kern: kerning]).width)
    }

    func width(of limit: NumericLimit) -> CGFloat {
        width(of: limit.widestText) + Self.caretRoom
    }
}
