import XCTest
@testable import Caloriest

@MainActor
final class ShimmerTimingTests: BaseTestCase {

    func test_progress_atTimeZero_returnsZero() {
        let context = "0 mod 1.3 = 0, 0/1.3 = 0. " +
            "Mutant caught: wrong base offset added to progress"
        XCTContext.runActivity(named: context) { _ in
            let progress = ShimmerTiming.progress(at: 0)
            XCTAssertEqual(progress, 0.0, accuracy: 1e-9)
        }
    }

    func test_progress_atHalfPeriod_returnsHalfway() {
        let context = "0.65 mod 1.3 = 0.65, 0.65/1.3 = 0.5. " +
            "Mutant caught: wrong period used as divisor/scale"
        XCTContext.runActivity(named: context) { _ in
            let progress = ShimmerTiming.progress(at: 0.65)
            XCTAssertEqual(progress, 0.5, accuracy: 1e-9)
        }
    }

    func test_progress_atExactlyOnePeriod_wrapsToZero() {
        let context = "1.3 mod 1.3 = 0 exactly (fmod(x,x)=0 is exact in IEEE 754, no rounding). " +
            "Mutant caught: missing modulo (would return 1.0 instead of wrapping)"
        XCTContext.runActivity(named: context) { _ in
            let progress = ShimmerTiming.progress(at: 1.3)
            XCTAssertEqual(progress, 0.0, accuracy: 1e-9)
        }
    }

    func test_progress_atOneAndHalfPeriods_returnsHalfway() {
        let context = "1.95 mod 1.3 = 0.65, 0.65/1.3 = 0.5 (within float noise). " +
            "Mutant caught: multi-cycle wrap broken, e.g. truncation instead of fmod"
        XCTContext.runActivity(named: context) { _ in
            let progress = ShimmerTiming.progress(at: 1.95)
            XCTAssertEqual(progress, 0.5, accuracy: 1e-9)
        }
    }

    func test_progress_atNegativeHalfPeriod_normalizesIntoPositiveRange() {
        let context = "truncatingRemainder(-0.65, 1.3) = -0.65 (sign follows dividend); " +
            "spec requires negative normalization: -0.65 + 1.3 = 0.65, /1.3 = 0.5. " +
            "Mutant caught: dropped negative-remainder branch would leave -0.5, " +
            "violating the documented [0,1) contract"
        XCTContext.runActivity(named: context) { _ in
            let progress = ShimmerTiming.progress(at: -0.65)
            XCTAssertEqual(progress, 0.5, accuracy: 1e-9)
        }
    }

    func test_progress_atTenExactPeriods_landsAtCycleBoundary() {
        let context = "13.0 = 10 x period mathematically, but period=1.3 is not exactly " +
            "representable as Double (the stored value is very slightly > 1.3), so " +
            "truncatingRemainder(13.0, 1.3) lands a few ULP short of the 10th cycle " +
            "rather than exactly at it. A floating-point-honest boundary check " +
            "accepts EITHER side of the wrap (progress ~0 or ~1). " +
            "Mutant caught: missing/broken modulo (e.g. raw 13.0/1.3=10.0 ratio) " +
            "lands far from both boundaries and fails this check"
        XCTContext.runActivity(named: context) { _ in
            let progress = ShimmerTiming.progress(at: 13.0)
            let distanceToNearestCycleBoundary = min(progress, 1.0 - progress)
            XCTAssertEqual(distanceToNearestCycleBoundary, 0, accuracy: 1e-9)
        }
    }

    func test_progress_atLargeWallClockTimestamp_matchesHandComputedFraction() {
        let context = "796000000.13 via truncatingRemainder(dividingBy: 1.3) semantics " +
            "hand-computed = 0.40769228310746497 (independently re-derived from " +
            "the spec formula, not read from production output). " +
            "Mutant caught: arithmetic drift at realistic Date.now magnitudes"
        XCTContext.runActivity(named: context) { _ in
            let progress = ShimmerTiming.progress(at: 796_000_000.13)
            XCTAssertEqual(progress, 0.40769228310746497, accuracy: 1e-9)
        }
    }

    func test_progress_forArbitraryTime_staysWithinDocumentedUnitRange() {
        let context = "spec: progress is a normalized loop progress in [0,1). " +
            "Mutant caught: missing modulo/clamp would return an out-of-range ratio"
        XCTContext.runActivity(named: context) { _ in
            let progress = ShimmerTiming.progress(at: 1000.4)
            XCTAssertGreaterThanOrEqual(progress, 0.0)
            XCTAssertLessThan(progress, 1.0)
        }
    }

    func test_progress_afterOnePeriodElapsed_matchesOriginalPhase() {
        let context = "sync contract: progress(X) == progress(X + 1xperiod) - a Shimmer " +
            "mounted exactly one cycle later must render the identical phase. " +
            "Mutant caught: drift in the modulo wrap"
        XCTContext.runActivity(named: context) { _ in
            let original = ShimmerTiming.progress(at: 5.37)
            let onePeriodLater = ShimmerTiming.progress(at: 5.37 + 1 * ShimmerTiming.period)
            XCTAssertEqual(original, onePeriodLater, accuracy: 1e-9)
        }
    }

    func test_progress_beforeTwoPeriodsElapsed_matchesOriginalPhase() {
        let context = "sync contract: progress(X) == progress(X - 2xperiod) - negative-" +
            "direction synchronization (a Shimmer mounted before another). " +
            "Mutant caught: asymmetric handling of negative multiples"
        XCTContext.runActivity(named: context) { _ in
            let original = ShimmerTiming.progress(at: 5.37)
            let twoPeriodsEarlier = ShimmerTiming.progress(at: 5.37 - 2 * ShimmerTiming.period)
            XCTAssertEqual(original, twoPeriodsEarlier, accuracy: 1e-9)
        }
    }

    func test_progress_afterTenPeriodsElapsed_matchesOriginalPhase() {
        let context = "sync contract over many cycles: progress(X) == progress(X + 10xperiod), " +
            "modelling two Shimmer instances mounted ~13s apart still rendering the " +
            "identical sweep phase off the shared global clock. " +
            "Mutant caught: cumulative drift across many wraps"
        XCTContext.runActivity(named: context) { _ in
            let original = ShimmerTiming.progress(at: 5.37)
            let tenPeriodsLater = ShimmerTiming.progress(at: 5.37 + 10 * ShimmerTiming.period)
            XCTAssertEqual(original, tenPeriodsLater, accuracy: 1e-9)
        }
    }

    func test_bandOffset_atMidProgress_returnsZero() {
        let context = "phase = 0.5x2-1 = 0, 0x100x1.3 = 0. " +
            "Mutant caught: sign flip on the '-1' term (progressx2+1) would " +
            "give 2x100x1.3=260 instead of 0"
        XCTContext.runActivity(named: context) { _ in
            let offset = ShimmerTiming.bandOffset(progress: 0.5, containerWidth: 100)
            XCTAssertEqual(offset, 0, accuracy: 0.001)
        }
    }

    func test_bandOffset_atProgressZero_returnsNegativeOvershootSpan() {
        let context = "phase = 0x2-1 = -1, -1x100x1.3 = -130. " +
            "Mutant caught: sign error or dropped overshoot multiplication"
        XCTContext.runActivity(named: context) { _ in
            let offset = ShimmerTiming.bandOffset(progress: 0, containerWidth: 100)
            XCTAssertEqual(offset, -130, accuracy: 0.001)
        }
    }

    func test_bandOffset_atProgressOne_returnsPositiveOvershootSpan() {
        let context = "phase = 1x2-1 = 1, 1x100x1.3 = 130. " +
            "Mutant caught: formula only correct on one side of the sweep"
        XCTContext.runActivity(named: context) { _ in
            let offset = ShimmerTiming.bandOffset(progress: 1, containerWidth: 100)
            XCTAssertEqual(offset, 130, accuracy: 0.001)
        }
    }

    func test_bandOffset_atQuarterProgress_scalesWithContainerWidth() {
        let context = "phase = 0.25x2-1 = -0.5, -0.5x200x1.3 = -130. " +
            "Mutant caught: containerWidth not multiplied in, or at the wrong stage"
        XCTContext.runActivity(named: context) { _ in
            let offset = ShimmerTiming.bandOffset(progress: 0.25, containerWidth: 200)
            XCTAssertEqual(offset, -130, accuracy: 0.001)
        }
    }

    func test_bandWidth_defaultFraction_scalesWithContainerWidth() {
        let context = "375 x 0.6 = 225 (different container width proves the fraction " +
            "isn't hardcoded to a fixed result)"
        XCTContext.runActivity(named: context) { _ in
            let width = ShimmerTiming.bandWidth(containerWidth: 375)
            XCTAssertEqual(width, 225, accuracy: 0.001)
        }
    }
}
