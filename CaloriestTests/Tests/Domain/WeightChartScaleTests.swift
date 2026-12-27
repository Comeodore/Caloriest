import XCTest
@testable import Caloriest

@MainActor
final class WeightChartScaleTests: BaseTestCase {

    private func assertTicks(
        _ ticks: [Double],
        equals expected: [Double],
        _ message: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(ticks.count, expected.count, message, file: file, line: line)
        for (tick, expectedTick) in zip(ticks, expected) {
            XCTAssertEqual(tick, expectedTick, accuracy: 0.0001, message, file: file, line: line)
        }
    }

    func test_make_oneWeight_hasAKilogramOnBothSides() throws {
        let scale = try XCTUnwrap(WeightChartScale.make(visibleKg: [80], targetKg: nil))
        XCTAssertEqual(
            scale.lowerKg, 79, accuracy: 0.0001,
            "A single sample 80 gives 79...81 (1 kg floor pad). A single sample has span 0, so 10% of span is 0 and " +
                "the 1 kg minimum floor wins: 80 − 1 = 79. Catches: a zero-padding bug when span is 0."
        )
        XCTAssertEqual(scale.upperKg, 81, accuracy: 0.0001, "80 + 1 = 81, same floor pad on the upper side.")
        XCTAssertFalse(scale.showsTargetLine, "No target was supplied, so the line must not show.")
    }

    func test_make_padsBy10PercentRoundedOutward() throws {
        let scale = try XCTUnwrap(WeightChartScale.make(visibleKg: [70, 83], targetKg: nil))
        XCTAssertEqual(
            scale.lowerKg, 68, accuracy: 0.0001,
            "pad = max(1, 10% of the span), rounded outward. span = 83 − 70 = 13, 10% = 1.3 (above the 1 kg floor). " +
                "70 − 1.3 = 68.7, rounded OUTWARD (down, away from the data) to 68. Catches: rounding to nearest " +
                "(which would give 69) instead of rounding outward."
        )
        XCTAssertEqual(
            scale.upperKg, 85, accuracy: 0.0001,
            "83 + 1.3 = 84.3, rounded outward (up, away from the data) to 85. Catches: rounding to nearest " +
                "(which would give 84) instead of rounding outward."
        )
    }

    func test_make_aTargetNearTheWeights_isOnTheChart() throws {
        let scale = try XCTUnwrap(WeightChartScale.make(visibleKg: [78, 80], targetKg: 76))
        XCTAssertEqual(
            scale.lowerKg, 75, accuracy: 0.0001,
            "Samples 78...80 with target 76 give the clearance domain with showsTargetLine true. Data-only domain is " +
                "77...81 (span 2, 10% pad 1 rounded outward with the 1 kg floor already engaged). target 76 extends " +
                "by 1 kg clearance to 75, and min(77, 75) = 75. The extended span (81 − 75 = 6) sits within 2.5x the " +
                "padded data span (4 x 2.5 = 10), so the target is admitted. Catches: the clearance constant " +
                "drifting away from 1 kg, which would shift this exact boundary."
        )
        XCTAssertEqual(
            scale.upperKg, 81, accuracy: 0.0001,
            "target + clearance (77) does not exceed the data-only upper bound (81), so the upper edge is " +
                "untouched by the target extension."
        )
        XCTAssertTrue(
            scale.showsTargetLine,
            "The 2.5x inclusion rule admits this target, so the dashed RuleMark must be shown."
        )
    }

    func test_make_aTargetFarFromTheWeights_isLeftOut() throws {
        let scale = try XCTUnwrap(WeightChartScale.make(visibleKg: [80], targetKg: 72))
        XCTAssertEqual(
            scale.lowerKg, 79, accuracy: 0.0001,
            "A single sample 80 with target 72 gives 79...81 and showsTargetLine false (the 2.5x rule rejects). " +
                "Data-only domain is 79...81 (span 2). Extending toward target 72 would need an extended span of 81 " +
                "− 71 = 10, which exceeds 2.5x the padded data span (2 x 2.5 = 5), so the target extension is " +
                "rejected outright and the data-only domain is returned unchanged."
        )
        XCTAssertEqual(scale.upperKg, 81, accuracy: 0.0001)
        XCTAssertFalse(
            scale.showsTargetLine,
            "Catches: the 2.5x inclusion rule using '<' instead of the correct comparison direction, which " +
                "would incorrectly admit a target this far from the data."
        )
    }

    func test_ticksKg_overTwoKilograms_standAtEveryHalf() {
        let scale = WeightChartScale(lowerKg: 79, upperKg: 81, showsTargetLine: false)
        assertTicks(
            scale.ticksKg, equals: [79, 79.5, 80, 80.5, 81],
            "Span 2 gives 5 ticks. Hand-enumerated from lowerKg by 0.5 kg steps up to and including upperKg. " +
                "Catches: an off-by-one that drops either boundary tick, or a step mismatch."
        )
    }

    func test_ticksKg_neverShowTheSameLabelTwice() {
        let scales = [
            WeightChartScale(lowerKg: 79, upperKg: 81, showsTargetLine: false),
            WeightChartScale(lowerKg: 79, upperKg: 82, showsTargetLine: false),
            WeightChartScale(lowerKg: 75, upperKg: 90, showsTargetLine: false),
            WeightChartScale(lowerKg: 0, upperKg: 2.5, showsTargetLine: false)
        ]
        for scale in scales {
            let labels = scale.ticksKg.map { MacroFormat.decimal($0, precision: scale.tickPrecision) }
            XCTAssertEqual(
                Set(labels).count, labels.count,
                "No two tick labels may format equal at the emitted precision (the duplicate-label regression guard) " +
                    "for scale \(scale.lowerKg)...\(scale.upperKg). Catches: tickPrecision and tickStepKg drifting " +
                    "out of sync, which would render two distinct tick values as the same on-screen label."
            )
        }
    }
}
