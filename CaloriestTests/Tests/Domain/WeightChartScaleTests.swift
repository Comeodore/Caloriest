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

    func test_make_emptyVisibleKg_returnsNil_expectedFromSpec() {
        XCTAssertNil(
            WeightChartScale.make(visibleKg: [], targetKg: nil),
            "Spec (handoff): 'nil on empty'. Catches: a mutant that substitutes WeightLimits' 30...220 range " +
                "instead of signalling 'no scale to compute' to the caller's fallback chain."
        )
    }

    func test_make_singleSample80_padsByFlooredOneKgBothSides_expectedFromSpec() throws {
        let scale = try XCTUnwrap(WeightChartScale.make(visibleKg: [80], targetKg: nil))
        XCTAssertEqual(
            scale.lowerKg, 79, accuracy: 0.0001,
            "Spec (handoff): 'single sample 80 -> 79...81 (1 kg floor pad)'. A single sample has span 0, so " +
                "10% of span is 0 and the 1 kg minimum floor wins: 80 − 1 = 79. Catches: a zero-padding bug " +
                "when span is 0."
        )
        XCTAssertEqual(scale.upperKg, 81, accuracy: 0.0001, "80 + 1 = 81, same floor pad on the upper side.")
        XCTAssertFalse(scale.showsTargetLine, "No target was supplied, so the line must not show.")
    }

    func test_make_span13_padsBy10PercentRoundedOutward_expectedFromSpec() throws {
        let scale = try XCTUnwrap(WeightChartScale.make(visibleKg: [70, 83], targetKg: nil))
        XCTAssertEqual(
            scale.lowerKg, 68, accuracy: 0.0001,
            "Spec (handoff): 'pad = max(1, 10% span) rounded outward'. span = 83 − 70 = 13, 10% = 1.3 (above " +
                "the 1 kg floor). 70 − 1.3 = 68.7, rounded OUTWARD (down, away from the data) to 68. Catches: " +
                "rounding to nearest (which would give 69) instead of rounding outward."
        )
        XCTAssertEqual(
            scale.upperKg, 85, accuracy: 0.0001,
            "83 + 1.3 = 84.3, rounded outward (up, away from the data) to 85. Catches: rounding to nearest " +
                "(which would give 84) instead of rounding outward."
        )
    }

    func test_make_targetKgWithinInclusionThreshold_extendsLowerBound_showsTargetLine_expectedFromSpec() throws {
        let scale = try XCTUnwrap(WeightChartScale.make(visibleKg: [78, 80], targetKg: 76))
        XCTAssertEqual(
            scale.lowerKg, 75, accuracy: 0.0001,
            "Spec (handoff): 'samples 78...80 + target 76 -> clearance domain with showsTargetLine true'. " +
                "Data-only domain is 77...81 (span 2, 10% pad 1 rounded outward with the 1 kg floor already " +
                "engaged). target 76 extends by 1 kg clearance to 75, and min(77, 75) = 75. The extended span " +
                "(81 − 75 = 6) sits within 2.5x the padded data span (4 x 2.5 = 10), so the target is admitted. " +
                "Catches: the clearance constant drifting away from 1 kg, which would shift this exact boundary."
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

    func test_make_singleSampleFarTarget_rejectsInclusion_showsTargetLineFalse_expectedFromSpec() throws {
        let scale = try XCTUnwrap(WeightChartScale.make(visibleKg: [80], targetKg: 72))
        XCTAssertEqual(
            scale.lowerKg, 79, accuracy: 0.0001,
            "Spec (handoff): 'single sample 80 + target 72 -> 79...81 showsTargetLine false (2.5x rule " +
                "rejects)'. Data-only domain is 79...81 (span 2). Extending toward target 72 would need an " +
                "extended span of 81 − 71 = 10, which exceeds 2.5x the padded data span (2 x 2.5 = 5), so the " +
                "target extension is rejected outright and the data-only domain is returned unchanged."
        )
        XCTAssertEqual(scale.upperKg, 81, accuracy: 0.0001)
        XCTAssertFalse(
            scale.showsTargetLine,
            "Catches: the 2.5x inclusion rule using '<' instead of the correct comparison direction, which " +
                "would incorrectly admit a target this far from the data."
        )
    }

    func test_make_targetInclusion_exactlyAtThreshold_admitsTarget_boundary_expectedFromSpec() throws {
        let scale = try XCTUnwrap(WeightChartScale.make(visibleKg: [80], targetKg: 77))
        XCTAssertEqual(
            scale.lowerKg, 76, accuracy: 0.0001,
            "Boundary hand-check: data-only domain for [80] is 79...81 (span 2). target 77 extends to " +
                "77 − 1 = 76 (rounded down, already integer), giving extended span 81 − 76 = 5, exactly 2.5x " +
                "the padded span of 2 (2 x 2.5 = 5). The inclusion rule is inclusive ('<='), so this exact " +
                "equality must admit the target."
        )
        XCTAssertTrue(
            scale.showsTargetLine,
            "Catches: a strict '<' comparison in the inclusion rule that would reject this exact-equality " +
                "boundary, even though the spec's '<=' phrasing (per caloriest-bmr-math-style boundary " +
                "convention: inclusive caps admit their own boundary) requires it to pass."
        )
    }

    func test_make_targetInclusion_justBelowThreshold_rejectsTarget_boundary_expectedFromSpec() throws {
        let scale = try XCTUnwrap(WeightChartScale.make(visibleKg: [80], targetKg: 76.9999999))
        XCTAssertEqual(
            scale.lowerKg, 79, accuracy: 0.0001,
            "Boundary hand-check: target 76.9999999 − 1 = 75.9999999, rounded DOWN to 75 (crossing the integer " +
                "threshold one ulp early), giving extended span 81 − 75 = 6 > 5 (2.5x the padded span of 2) -> " +
                "rejected, falling back to the unmodified data-only domain 79...81."
        )
        XCTAssertFalse(
            scale.showsTargetLine,
            "Catches: an inclusion check that is off by one rounding step, which would admit this " +
                "just-outside-threshold target instead of rejecting it."
        )
    }

    func test_tickStepKg_span2_selectsHalfKgStep_boundary_expectedFromSpec() {
        let scale = WeightChartScale(lowerKg: 79, upperKg: 81, showsTargetLine: false)
        XCTAssertEqual(
            scale.tickStepKg, 0.5,
            "Spec (handoff): 'span 2 -> step 0.5'. 2 / 0.5 = 4, exactly at maxTickIntervals (4), and the " +
                "inclusive '<=' comparison picks the first (finest) step that satisfies it. Catches: an " +
                "exclusive '<' that would skip 0.5 and fall through to the coarser 1 kg step."
        )
    }

    func test_tickStepKg_spanJustAbove2_selectsOneKgStep_boundary_expectedFromSpec() {
        let scale = WeightChartScale(lowerKg: 0, upperKg: 2.5, showsTargetLine: false)
        XCTAssertEqual(
            scale.tickStepKg, 1,
            "2.5 / 0.5 = 5 > 4 rejects the 0.5 step; 2.5 / 1 = 2.5 <= 4 accepts the 1 kg step. Catches: the " +
                "step-selection boundary being off by one, which would still pick 0.5 for a span just over 2."
        )
    }

    func test_tickStepKg_span3To4_selectsOneKgIntegerStep_expectedFromSpec() {
        let span3 = WeightChartScale(lowerKg: 79, upperKg: 82, showsTargetLine: false)
        XCTAssertEqual(span3.tickStepKg, 1, "Spec (handoff): 'span 3-4 -> step 1 kg integer ticks'.")
        let span4 = WeightChartScale(lowerKg: 79, upperKg: 83, showsTargetLine: false)
        XCTAssertEqual(span4.tickStepKg, 1)
    }

    func test_tickStepKg_span15_selectsFiveKgStep_expectedFromSpec() {
        let scale = WeightChartScale(lowerKg: 75, upperKg: 90, showsTargetLine: false)
        XCTAssertEqual(
            scale.tickStepKg, 5,
            "Spec (handoff): 'span 15 -> step 5'. 15/1 = 15, 15/2 = 7.5, both > 4; 15/5 = 3 <= 4 accepts. " +
                "Catches: the step list ordering or comparison skipping past 5 to 10."
        )
    }

    func test_tickPrecision_belowOneKgStep_isOne_expectedFromSpec() {
        let scale = WeightChartScale(lowerKg: 79, upperKg: 81, showsTargetLine: false)
        XCTAssertEqual(
            scale.tickPrecision, 1,
            "Spec (handoff): 'span 2 -> ... precision 1'. A 0.5 kg step needs one decimal place to render " +
                "distinctly from its neighbours. Catches: precision hardcoded to 0 regardless of step size."
        )
    }

    func test_tickPrecision_integerStep_isZero_expectedFromSpec() {
        let scale = WeightChartScale(lowerKg: 79, upperKg: 82, showsTargetLine: false)
        XCTAssertEqual(
            scale.tickPrecision, 0,
            "A 1 kg step needs no decimal place. Catches: precision hardcoded to 1 regardless of step size."
        )
    }

    func test_ticksKg_span2_returnsFiveHalfKgValues_expectedFromSpec() {
        let scale = WeightChartScale(lowerKg: 79, upperKg: 81, showsTargetLine: false)
        assertTicks(
            scale.ticksKg, equals: [79, 79.5, 80, 80.5, 81],
            "Spec (handoff): 'span 2 -> ... 5 ticks'. Hand-enumerated from lowerKg by 0.5 kg steps up to and " +
                "including upperKg. Catches: an off-by-one that drops either boundary tick, or a step mismatch."
        )
    }

    func test_ticksKg_span3To4_returnsIntegerValues_expectedFromSpec() {
        let scale = WeightChartScale(lowerKg: 79, upperKg: 82, showsTargetLine: false)
        assertTicks(
            scale.ticksKg, equals: [79, 80, 81, 82],
            "Hand-enumerated from 79 to 82 by whole-kg steps."
        )
    }

    func test_ticksKg_span15_returnsFiveKgSteps_expectedFromSpec() {
        let scale = WeightChartScale(lowerKg: 75, upperKg: 90, showsTargetLine: false)
        assertTicks(
            scale.ticksKg, equals: [75, 80, 85, 90],
            "Spec (handoff): 'span 15 -> step 5'. Hand-enumerated from 75 to 90 by 5 kg steps."
        )
    }

    func test_ticksKg_noTwoLabelsFormatEqual_regressionGuard_expectedFromSpec() {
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
                "Spec (handoff): 'assert no two tick labels format equal at the emitted precision (the " +
                    "duplicate-label regression guard)' for scale \(scale.lowerKg)...\(scale.upperKg). Catches: " +
                    "tickPrecision and tickStepKg drifting out of sync, which would render two distinct tick " +
                    "values as the same on-screen label."
            )
        }
    }

    func test_fallback_matchesWeightLimitsRange_showsTargetLineFalse_expectedFromSpec() {
        XCTAssertEqual(
            WeightChartScale.fallback.lowerKg, WeightLimits.minKg,
            "Spec (docs/features/weight.md Data & DI): the fallback scale is the last link in Plot.make's " +
                "chain when there is no data at all — it must span the full valid input range, not an " +
                "arbitrary placeholder."
        )
        XCTAssertEqual(WeightChartScale.fallback.upperKg, WeightLimits.maxKg)
        XCTAssertFalse(WeightChartScale.fallback.showsTargetLine)
    }
}
