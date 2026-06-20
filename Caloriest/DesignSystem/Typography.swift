import SwiftUI
import UIKit

enum AppUIFont {

    static let numericInput = rounded(size: 44, weight: .bold)
    static let amountField = rounded(size: 16, weight: .semibold)
    static let macroField = rounded(size: 15, weight: .semibold)
    static let gramsChip = rounded(size: 13, weight: .semibold)
    static let recipeRowKcal = rounded(size: 14, weight: .semibold)
    static let cookedWeight = rounded(size: 24, weight: .bold)
    static let cookedWeightHero = rounded(size: 32, weight: .bold)

    static func rounded(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let base = UIFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
        guard let descriptor = base.fontDescriptor.withDesign(.rounded) else { return base }
        return UIFont(descriptor: descriptor, size: size)
    }
}

enum AppFont {

    static let revealHero = Font.system(size: 88, weight: .bold, design: .rounded).monospacedDigit()
    static let quickAddKcal = Font.system(size: 56, weight: .bold, design: .rounded).monospacedDigit()
    static let heroMetric = Font.system(size: 48, weight: .bold, design: .rounded).monospacedDigit()
    static let numericInput = Font.system(size: 44, weight: .bold, design: .rounded).monospacedDigit()
    static let welcomeH1 = Font.system(size: 38, weight: .bold, design: .default)
    static let heroRemaining = Font.system(size: 36, weight: .bold, design: .rounded).monospacedDigit()
    static let launchWordmark = Font.system(size: 42, weight: .bold, design: .rounded)
    static let largeTitle = Font.system(size: 34, weight: .bold, design: .default)
    static let dateTitle = Font.system(size: 30, weight: .bold, design: .default)
    static let title1 = Font.system(size: 28, weight: .bold, design: .default)
    static let paceBig = Font.system(size: 28, weight: .bold, design: .rounded).monospacedDigit()
    static let weeklyAvg = Font.system(size: 24, weight: .bold, design: .rounded).monospacedDigit()
    static let title2 = Font.system(size: 22, weight: .bold, design: .default)
    static let usernameInput = Font.system(size: 22, weight: .semibold, design: .default)
    static let mealKcal = Font.system(size: 17, weight: .bold, design: .rounded).monospacedDigit()
    static let title3 = Font.system(size: 20, weight: .semibold, design: .default)
    static let scanStageTitle = Font.system(size: 18, weight: .semibold, design: .default)
    static let headline = Font.system(size: 17, weight: .semibold, design: .default)
    static let body = Font.system(size: 17, weight: .regular, design: .default)
    static let bodyEmph = Font.system(size: 17, weight: .semibold, design: .default)
    static let callout = Font.system(size: 16, weight: .regular, design: .default)
    static let kcalRowValue = Font.system(size: 16, weight: .bold, design: .rounded).monospacedDigit()
    static let rowTitle = Font.system(size: 15, weight: .semibold, design: .default)
    static let launchTagline = Font.system(size: 17, weight: .medium, design: .default)
    static let subhead = Font.system(size: 15, weight: .regular, design: .default)
    static let secondaryNote = Font.system(size: 14, weight: .regular, design: .default)
    static let unitLabel = Font.system(size: 14, weight: .medium, design: .default)
    static let chipLabel = Font.system(size: 13, weight: .medium, design: .default)
    static let footnote = Font.system(size: 13, weight: .regular, design: .default)
    static let inlineBadge = Font.system(size: 12, weight: .semibold, design: .default)
    static let eyebrow = Font.system(size: 11, weight: .semibold, design: .default)
    static let kcalUnitSmall = Font.system(size: 10, weight: .medium, design: .default)
    static let usernamePillLabel = Font.system(size: 12.5, weight: .medium, design: .default)
    static let ctaBadge = Font.system(size: 13, weight: .bold, design: .default)
    static let caption1 = Font.system(size: 12, weight: .regular, design: .default)
    static let caption2 = Font.system(size: 11, weight: .medium, design: .default)
    static let stepCounter = Font.system(size: 11, weight: .medium, design: .monospaced)
    static let tabBarLabel = Font.system(size: 10, weight: .medium, design: .default)
}
