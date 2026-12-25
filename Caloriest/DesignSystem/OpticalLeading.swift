import SwiftUI
import UIKit

extension UIFont {

    func leadingInk(of text: String) -> CGFloat {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: self]))
        let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        return ink.isNull ? 0 : ink.minX
    }

    func opticalShift(of number: String) -> CGFloat {
        AppUIFont.captionStemInk - leadingInk(of: String(number.prefix(1)))
    }
}

extension View {

    func opticalLeading(_ number: String, font: UIFont, animation: Animation) -> some View {
        let shift = font.opticalShift(of: number)
        return padding(.leading, shift)
            .animation(animation, value: shift)
    }
}
