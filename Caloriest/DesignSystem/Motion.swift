import SwiftUI

enum AppMotion {

    enum Duration {

        static let onbFwd: Double = 0.36
        static let onbBwd: Double = 0.36
        static let onbRise: Double = 0.54
        static let onbPop: Double = 0.42
        static let onbFadeUp: Double = 0.22
        static let onbFadeUpLong: Double = 0.24
        static let onbSheetIn: Double = 0.32
        static let onbSheetOut: Double = 0.28
        static let backdropFade: Double = 0.22
        static let toastIn: Double = 0.28
        static let swipeSettle: Double = 0.52
        static let deleteBrightness: Double = 0.18
        static let rowCollapse: Double = 0.44
        static let sectionContentOpacity: Double = 0.26
        static let sectionContentTranslate: Double = 0.36
        static let sectionContentOpacityDelay: Double = 0.08
        static let sectionContentTranslateDelay: Double = 0.06
        static let heroDetailsHeight: Double = 0.36
        static let heroDetailsOpacity: Double = 0.24
        static let heroDetailsTranslate: Double = 0.32
        static let heroDetailsOpacityDelay: Double = 0.10
        static let heroDetailsTranslateDelay: Double = 0.08
        static let sectionSeparator: Double = 0.28
        static let countTween: Double = 0.68
        static let countTweenShort: Double = 0.56
        static let countLabelSlide: Double = 0.36
        static let undoPlateIn: Double = 0.48
        static let ringDashoffset: Double = 0.54
        static let macroBarFill: Double = 0.54
        static let weekStripSlide: Double = 0.32
        static let weekNavContentOpacity: Double = 0.22
        static let weekNavContentTranslate: Double = 0.28
        static let weekNavContentOpacityDelay: Double = 0.06
        static let weekNavContentTranslateDelay: Double = 0.04
        static let dayPageSlide: Double = 0.45
        static let coldDayReveal: Double = 0.28
        static let disclosureGrid: Double = 0.36
        static let segmentedThumb: Double = 0.22
        static let onbSexSegThumb: Double = 0.28
        static let chevronRotate: Double = 0.28
        static let backButtonPress: Double = 0.14
        static let recipeProgressFill: Double = 0.48
        static let recipeProgressFillDelay: Double = 0.12
        static let recipeRowKcalTween: Double = 0.38
        static let recipePreviewTween: Double = 0.52
        static let recipeRowInsert: Double = 0.32
        static let recipeFocusRing: Double = 0.16
        static let recipeHighlightFade: Double = 0.6
        static let recipeCtaColor: Double = 0.18
        static let foodImageFade: Double = 0.3
        static let searchDebounce: Double = 0.25
        static let geminiPhase: Double = 0.32
        static let geminiHeaderIn: Double = 0.3
        static let geminiBorderSpin: Double = 2.2
        static let geminiCtaPress: Double = 0.15
        static let scannerWarmup: Double = 0.32
        static let weightRangeSwitch: Double = 0.42
        static let weightScrubCallout: Double = 0.16
        static let weighInRoutePresent: Double = 0.35
        static let weighInRouteDataDeadline: Double = 1.2
        static let weightSaveReveal: Double = 0.5
        static let authRoute: Double = 0.5
        static let launchSpin: Double = 1.5
        static let launchOverlayFade: Double = 0.22
    }

    enum Launch {

        static let oneSpin: Animation = .timingCurve(0.6, 0.1, 0.4, 0.9, duration: Duration.launchSpin)
        static let overlayFade: Animation = .smooth(duration: Duration.launchOverlayFade, extraBounce: 0)
    }

    static let standard: Animation = .timingCurve(0.32, 0.72, 0, 1, duration: 0.36)
    static let standardCurve: UnitCurve = .bezier(
        startControlPoint: UnitPoint(x: 0.32, y: 0.72),
        endControlPoint: UnitPoint(x: 0, y: 1)
    )
    static let ease: Animation = .timingCurve(0.4, 0, 0.2, 1, duration: 0.28)
    static let overshoot: Animation = .timingCurve(0.34, 1.56, 0.64, 1, duration: 0.54)
    static let smooth: Animation = .smooth(duration: 0.5, extraBounce: 0)
    static let dayPage: Animation = .timingCurve(0.45, 0, 0.55, 1, duration: Duration.dayPageSlide)
    static let countTween: Animation = .timingCurve(0.215, 0.61, 0.355, 1, duration: Duration.countTween)
    static let countTweenShort: Animation = .timingCurve(0.215, 0.61, 0.355, 1, duration: Duration.countTweenShort)
    static let geminiHeaderIn: Animation = .timingCurve(0.25, 1.3, 0.45, 1, duration: Duration.geminiHeaderIn)

    static func standard(duration: Double) -> Animation {
        .timingCurve(0.32, 0.72, 0, 1, duration: duration)
    }

    static func ease(duration: Double) -> Animation {
        .timingCurve(0.4, 0, 0.2, 1, duration: duration)
    }

    static func overshoot(duration: Double) -> Animation {
        .timingCurve(0.34, 1.56, 0.64, 1, duration: duration)
    }

    static func easeOutCubic(duration: Double) -> Animation {
        .timingCurve(0.215, 0.61, 0.355, 1, duration: duration)
    }

    static func smooth(duration: Double) -> Animation {
        .smooth(duration: duration, extraBounce: 0)
    }
}
