import SwiftUI

enum AppColor {

    static let bgBase = Color("bg.base")
    static let bgElevated = Color("bg.elevated")
    static let bgOverlay = Color("bg.overlay")
    static let bgTint = Color("bg.tint")
    static let bgTintStrong = Color("bg.tintStrong")
    static let segmentThumb = Color("segment.thumb")
    static let textPrimary = Color("text.primary")
    static let textSecondary = Color("text.secondary")
    static let textTertiary = Color("text.tertiary")
    static let textOnAccent = Color("text.onAccent")
    static let textLink = Color("text.link")
    static let accentProtein = Color("accent.protein")
    static let accentFat = Color("accent.fat")
    static let accentCarbs = Color("accent.carbs")
    static let accentCalories = Color("accent.calories")
    static let accentSystem = Color("accent.system")
    static let accentWarn = Color("accent.warn")
    static let accentCta = Color("accent.cta")
    static let borderGlass = Color("border.glass")
    static let borderGlassDark = Color("border.glassDark")
    static let separator = Color("separator")
    static let ringTintProtein = Color("ringTint.protein")
    static let ringTintFat = Color("ringTint.fat")
    static let ringTintCarbs = Color("ringTint.carbs")
    static let ringTintCalories = Color("ringTint.calories")
    static let brandOlive = Color("brand.olive")
    static let destructive = Color("accent.destructive")
    static let rowSolid = Color("row.solid")

    static let avatarGradientStart = Color(
        red: 185.0 / 255.0,
        green: 199.0 / 255.0,
        blue: 224.0 / 255.0
    ).opacity(0.92)

    static let avatarGradientEnd = Color(
        red: 235.0 / 255.0,
        green: 219.0 / 255.0,
        blue: 211.0 / 255.0
    ).opacity(0.92)

    static let geminiSparkStart = Color(
        red: 66.0 / 255.0,
        green: 133.0 / 255.0,
        blue: 244.0 / 255.0
    )

    static let geminiSparkMid = Color(
        red: 155.0 / 255.0,
        green: 114.0 / 255.0,
        blue: 203.0 / 255.0
    )

    static let geminiSparkEnd = Color(
        red: 217.0 / 255.0,
        green: 101.0 / 255.0,
        blue: 112.0 / 255.0
    )

    static let geminiSparkGradient = LinearGradient(
        colors: [geminiSparkStart, geminiSparkMid, geminiSparkEnd],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    enum Onb {

        static let bg = Color("onb.bg")
        static let elevated = Color("onb.elevated")
        static let tint = Color("onb.tint")
        static let tintStrong = Color("onb.tintStrong")
        static let text = Color("onb.text")
        static let textSec = Color("onb.textSec")
        static let textTer = Color("onb.textTer")
        static let accent = Color("onb.accent")
        static let cta = Color("onb.cta")
        static let ctaShadow = Color("onb.ctaShadow")
        static let elevationShadow = Color("onb.elevationShadow")
        static let positive = Color("onb.positive")
        static let negative = Color("onb.negative")
        static let warn = Color("onb.warn")
        static let border = Color("onb.border")
        static let borderDark = Color("onb.borderDark")
        static let separator = Color("onb.separator")
        static let yearWheelBackdropDim = Color(
            red: 10.0 / 255.0,
            green: 10.0 / 255.0,
            blue: 15.0 / 255.0
        ).opacity(0.36)
    }

    enum Launch {

        static let ringArc = Color("launch.ringArc")
        static let track = Color("launch.track")
        static let endDot = Color("launch.endDot")
    }
}
