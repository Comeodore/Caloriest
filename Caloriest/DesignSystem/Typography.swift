import SwiftUI
import UIKit

enum AppUIFont {

    static let heroNumber = rounded(size: 44, weight: .bold)
    static let measureNumber = rounded(size: 52, weight: .bold)
    static let paceNumber = rounded(size: 28, weight: .bold)
    static let captionStemInk = UIFont.systemFont(ofSize: 13).leadingInk(of: "H")
    static let numericInput = rounded(size: 44, weight: .bold)
    static let amountField = rounded(size: 16, weight: .semibold)
    static let macroField = rounded(size: 15, weight: .semibold)
    static let gramsChip = rounded(size: 13, weight: .semibold)

    static func rounded(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let base = UIFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
        guard let descriptor = base.fontDescriptor.withDesign(.rounded) else { return base }
        return UIFont(descriptor: descriptor, size: size)
    }
}

enum AppFont {

    static let revealHero = Font.system(size: 88, weight: .bold, design: .rounded).monospacedDigit()
    static let largeTitle = Font.system(size: 34, weight: .bold, design: .default)
    static let welcomeH1 = Font.system(size: 38, weight: .bold, design: .default)
    static let measureHero = Font(AppUIFont.measureNumber)
    static let heroRemaining = Font(AppUIFont.heroNumber)
    static let dateTitle = Font.system(size: 30, weight: .bold, design: .default)
    static let paceBig = Font(AppUIFont.paceNumber)
    static let title2 = Font.system(size: 22, weight: .bold, design: .default)
    static let mealKcal = Font.system(size: 17, weight: .bold, design: .rounded).monospacedDigit()
    static let title3 = Font.system(size: 20, weight: .semibold, design: .default)
    static let scanStageTitle = Font.system(size: 18, weight: .semibold, design: .default)
    static let headline = Font.system(size: 17, weight: .semibold, design: .default)
    static let body = Font.system(size: 17, weight: .regular, design: .default)
    static let bodyEmph = Font.system(size: 17, weight: .semibold, design: .default)
    static let callout = Font.system(size: 16, weight: .regular, design: .default)
    static let kcalRowValue = Font.system(size: 16, weight: .bold, design: .rounded).monospacedDigit()
    static let rowTitle = Font.system(size: 15, weight: .semibold, design: .default)
    static let subhead = Font.system(size: 15, weight: .regular, design: .default)
    static let secondaryNote = Font.system(size: 14, weight: .regular, design: .default)
    static let unitLabel = Font.system(size: 14, weight: .medium, design: .default)
    static let chipLabel = Font.system(size: 13, weight: .medium, design: .default)
    static let footnote = Font.system(size: 13, weight: .regular, design: .default)
    static let sectionLabel = Font.system(size: 13, weight: .semibold, design: .default)
    static let inlineBadge = Font.system(size: 12, weight: .semibold, design: .default)
    static let eyebrow = Font.system(size: 11, weight: .semibold, design: .default)
    static let kcalUnitSmall = Font.system(size: 11, weight: .medium, design: .default)
    static let ctaBadge = Font.system(size: 13, weight: .bold, design: .default)
    static let caption1 = Font.system(size: 12, weight: .regular, design: .default)
    static let caption2 = Font.system(size: 11, weight: .medium, design: .default)
}
