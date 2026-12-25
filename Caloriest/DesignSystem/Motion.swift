import SwiftUI

enum AppMotion {

    enum Duration {

        static let onbFwd: Double = 0.36
        static let onbRise: Double = 0.54
        static let onbPop: Double = 0.42
        static let backdropFade: Double = 0.22
        static let toastIn: Double = 0.28
        static let swipeSettle: Double = 0.35
        static let swipeStretch: Double = 0.15
        static let deleteBrightness: Double = 0.18
        static let rowCollapse: Double = 0.4
        static let rowsSettle: Double = 0.5
        static let sectionContentOpacity: Double = 0.26
        static let sectionContentTranslate: Double = 0.36
        static let heroDetailsHeight: Double = 0.36
        static let sectionSeparator: Double = 0.28
        static let countTween: Double = 0.68
        static let countTweenShort: Double = 0.56
        static let countLabelSlide: Double = 0.36
        static let undoPlateIn: Double = 0.48
        static let ringDashoffset: Double = 0.54
        static let macroBarFill: Double = 0.54
        static let dayPageSlide: Double = 0.4
        static let dayPageFromFinger: Double = 0.34
        static let coldDayReveal: Double = 0.28
        static let disclosureGrid: Double = 0.36
        static let segmentedThumb: Double = 0.22
        static let chevronRotate: Double = 0.28
        static let rowHighlightFade: Double = 0.3
        static let rowHighlightHold: Double = 0.3
        static let pressScale: Double = 0.18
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
        static let weightRangeSwitch: Double = 0.42
        static let weightChart: Double = 0.52
        static let wheelAlign: Double = 0.15
        static let weightScrubCallout: Double = 0.16
        static let weighInRoutePresent: Double = 0.35
        static let weighInRouteDataDeadline: Double = 1.2
        static let authRoute: Double = 0.5
        static let launchSpin: Double = 1.5
        static let launchSpinLead: Double = 0.35
        static let launchOverlayFade: Double = 0.22
        static let launchFinishTurn: Double = 0.3
        static let launchWordmarkLeave: Double = 0.5
        static let launchLanding: Double = 0.8
        static let launchSceneryFade: Double = 0.5
        static let launchSceneryLead: Double = 0.18
        static let tabsPrewarm: Double = 1
        static let tabsPrewarmLead: Double = 0.5
        static let sheetClears: Double = 0.12
        static let heldRoomCloses: Double = 1
        static let listDropsTheRow: Double = 0.1
        static let revealCount: Double = 1.3
        static let revealLead: Double = 0.3
        static let riseLead: Double = 0.35
        static let riseStagger: Double = 0.12
        static let welcomeRingDraw: Double = 1.2
        static let welcomeRingLead: Double = 0.1
        static let welcomeRingStagger: Double = 0.08
        static let welcomeGrow: Double = 1.5
        static let welcomeGrowLead: Double = 0.3
    }

    enum Launch {

        static let spinTiming = CAMediaTimingFunction(controlPoints: 0.6, 0.1, 0.4, 0.9)
        static let spinCurve: UnitCurve = .bezier(
            startControlPoint: UnitPoint(x: 0.6, y: 0.1),
            endControlPoint: UnitPoint(x: 0.4, y: 0.9)
        )
        static let overlayFade: Animation = .smooth(duration: Duration.launchOverlayFade, extraBounce: 0)
        static let finishTurn: Animation = .timingCurve(0.25, 0.3, 0.3, 1, duration: Duration.launchFinishTurn)
        static let wordmarkLeave: Animation = .smooth(duration: Duration.launchWordmarkLeave, extraBounce: 0)
            .delay(Duration.welcomeRingLead)
        static let landing: Animation = .smooth(duration: Duration.launchLanding, extraBounce: 0)
        static let sceneryFade: Animation = .smooth(duration: Duration.launchSceneryFade, extraBounce: 0)
            .delay(Duration.launchSceneryLead)
    }

    static let standard: Animation = .smooth(duration: 0.36, extraBounce: 0)
    static let standardCurve: UnitCurve = .bezier(
        startControlPoint: UnitPoint(x: 0.32, y: 0.72),
        endControlPoint: UnitPoint(x: 0, y: 1)
    )
    static let ease: Animation = .smooth(duration: 0.28, extraBounce: 0)
    static let dayPage: Animation = .smooth(duration: Duration.dayPageSlide, extraBounce: 0)
    static let weightChart: Animation = .smooth(duration: Duration.weightChart, extraBounce: 0)
    static let dayPageFromFinger: Animation = .snappy(duration: Duration.dayPageFromFinger, extraBounce: 0)
    static let countTween: Animation = .timingCurve(0.215, 0.61, 0.355, 1, duration: Duration.countTween)
    static let countTweenShort: Animation = .timingCurve(0.215, 0.61, 0.355, 1, duration: Duration.countTweenShort)
    static let geminiHeaderIn: Animation = .timingCurve(0.25, 1.3, 0.45, 1, duration: Duration.geminiHeaderIn)

    static func standard(duration: Double) -> Animation {
        .smooth(duration: duration, extraBounce: 0)
    }

    static func ease(duration: Double) -> Animation {
        .smooth(duration: duration, extraBounce: 0)
    }

    static func easeOutCubic(duration: Double) -> Animation {
        .timingCurve(0.215, 0.61, 0.355, 1, duration: duration)
    }

    static func smooth(duration: Double) -> Animation {
        .smooth(duration: duration, extraBounce: 0)
    }

    static let revealCount: Animation = .timingCurve(0.16, 1, 0.3, 1, duration: Duration.revealCount)

    static func staggeredRise(_ order: Int) -> Animation {
        .smooth(duration: Duration.onbRise, extraBounce: 0)
            .delay(Duration.riseLead + Duration.riseStagger * Double(order))
    }

    static let welcomeGrow: Animation = .smooth(duration: Duration.welcomeGrow, extraBounce: 0)
        .delay(Duration.welcomeGrowLead)

    static func welcomeRing(_ index: Int) -> Animation {
        .smooth(duration: Duration.welcomeRingDraw, extraBounce: 0)
            .delay(Duration.welcomeRingLead + Duration.welcomeRingStagger * Double(index))
    }
}
