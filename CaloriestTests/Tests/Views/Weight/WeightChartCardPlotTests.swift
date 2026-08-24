import XCTest
@testable import Caloriest

@MainActor
final class WeightChartCardPlotTests: BaseTestCase {

    private func now() throws -> Date {
        var components = DateComponents()
        components.year = 2026
        components.month = 8
        components.day = 24
        components.hour = 12
        return try XCTUnwrap(AppCalendar.shared.date(from: components))
    }

    private func sample(daysAgo: Int, kg: Double, from referenceNow: Date) throws -> WeightSample {
        let today = AppCalendar.shared.startOfDay(for: referenceNow)
        let date = try XCTUnwrap(AppCalendar.shared.date(byAdding: .day, value: -daysAgo, to: today))
        return try XCTUnwrap(WeightSample(day: CalendarDay(date: date, timeZone: .current), kg: kg))
    }

    func test_make_visibleNonEmpty_scaleDerivesFromVisibleAndTarget_expectedFromSpec() throws {
        let referenceNow = try now()
        let single = try sample(daysAgo: 0, kg: 70, from: referenceNow)
        let plot = WeightChartCard.Plot.make(
            samples: [single], visible: [single], range: .week, targetKg: nil, now: referenceNow
        )
        XCTAssertEqual(
            plot.scale.lowerKg, 69, accuracy: 0.0001,
            "Spec: with a non-empty visible set, the scale must come from WeightChartScale.make(visibleKg: " +
                "visible, targetKg:). A single 70 kg sample pads by the 1 kg floor: 70 - 1 = 69. Catches: the " +
                "scale being derived from 'samples' or an unrelated fallback when 'visible' already has data."
        )
        XCTAssertEqual(plot.scale.upperKg, 71, accuracy: 0.0001)
    }

    func test_make_visibleEmptySamplesNonEmpty_scaleFallsBackToAllSamplesIgnoringTarget_expectedFromSpec() throws {
        let referenceNow = try now()
        let single = try sample(daysAgo: 400, kg: 80, from: referenceNow)
        let plot = WeightChartCard.Plot.make(
            samples: [single], visible: [], range: .week, targetKg: 90, now: referenceNow
        )
        XCTAssertEqual(
            plot.scale.lowerKg, 79, accuracy: 0.0001,
            "Spec (handoff): 'scale fallback chain (visible -> all-samples-no-target -> fallback)'. With no " +
                "visible entries in the selected range but real history elsewhere, the scale must fall back " +
                "to ALL samples (single 80 kg sample -> 79...81), completely ignoring the supplied targetKg. " +
                "Catches: the fallback call forwarding the real targetKg instead of nil, which would either " +
                "extend the domain or show a target line derived from off-screen data."
        )
        XCTAssertEqual(plot.scale.upperKg, 81, accuracy: 0.0001)
        XCTAssertFalse(
            plot.scale.showsTargetLine,
            "The 'all-samples-no-target' fallback call passes targetKg: nil explicitly, so a target line must " +
                "never show here even though a targetKg was supplied to Plot.make."
        )
        XCTAssertNil(plot.targetLineKg, "targetLineKg must be nil whenever the resolved scale's showsTargetLine is false.")
    }

    func test_make_visibleAndSamplesBothEmpty_scaleIsFallback_expectedFromSpec() throws {
        let referenceNow = try now()
        let plot = WeightChartCard.Plot.make(samples: [], visible: [], range: .week, targetKg: 90, now: referenceNow)
        XCTAssertEqual(
            plot.scale, WeightChartScale.fallback,
            "Spec (handoff): with no data at all, both scale-derivation attempts return nil and the chain " +
                "bottoms out at WeightChartScale.fallback (the full WeightLimits range). Catches: a crash or a " +
                "spurious 0...0 scale when there is nothing to plot."
        )
    }

    func test_make_showsSymbols_exactly20Visible_isTrue_boundary_expectedFromSpec() throws {
        let referenceNow = try now()
        let visible = try (0..<20).map { try sample(daysAgo: $0, kg: 70, from: referenceNow) }
        let plot = WeightChartCard.Plot.make(samples: visible, visible: visible, range: .month, targetKg: nil, now: referenceNow)
        XCTAssertTrue(
            plot.showsSymbols,
            "Spec (docs/features/weight.md Chart): 'Point symbols only while the visible range holds <= 20 " +
                "entries'. Exactly 20 is the inclusive boundary. Catches: a strict '<' comparison that would " +
                "exclude this boundary count."
        )
    }

    func test_make_showsSymbols_21Visible_isFalse_boundary_expectedFromSpec() throws {
        let referenceNow = try now()
        let visible = try (0..<21).map { try sample(daysAgo: $0, kg: 70, from: referenceNow) }
        let plot = WeightChartCard.Plot.make(samples: visible, visible: visible, range: .month, targetKg: nil, now: referenceNow)
        XCTAssertFalse(
            plot.showsSymbols,
            "21 visible entries crosses the 20-entry symbol budget. Catches: an off-by-one that would still " +
                "show symbols at 21."
        )
    }

    func test_make_showsSymbols_zeroVisible_isFalse_expectedFromSpec() throws {
        let referenceNow = try now()
        let historical = try sample(daysAgo: 400, kg: 70, from: referenceNow)
        let plot = WeightChartCard.Plot.make(samples: [historical], visible: [], range: .week, targetKg: nil, now: referenceNow)
        XCTAssertFalse(
            plot.showsSymbols,
            "Spec: an empty visible range has nothing to mark with a point symbol. Catches: the '<= 20' guard " +
                "alone (0 <= 20 is true) without the accompanying '!visible.isEmpty' guard."
        )
    }

    func test_make_targetLineKg_nilWhenScaleRejectsInclusion_expectedFromSpec() throws {
        let referenceNow = try now()
        let single = try sample(daysAgo: 0, kg: 80, from: referenceNow)
        let plot = WeightChartCard.Plot.make(samples: [single], visible: [single], range: .week, targetKg: 200, now: referenceNow)
        XCTAssertFalse(plot.scale.showsTargetLine, "Precondition: a target this far from the data must fail the 2.5x inclusion rule.")
        XCTAssertNil(
            plot.targetLineKg,
            "Spec: targetLineKg must mirror scale.showsTargetLine, never the raw targetKg argument. Catches: " +
                "targetLineKg being set unconditionally to the supplied targetKg regardless of the scale's " +
                "own inclusion decision."
        )
    }

    func test_make_targetLineKg_equalsTargetWhenScaleAdmitsInclusion_expectedFromSpec() throws {
        let referenceNow = try now()
        let visible = try [sample(daysAgo: 2, kg: 78, from: referenceNow), sample(daysAgo: 0, kg: 80, from: referenceNow)]
        let plot = WeightChartCard.Plot.make(samples: visible, visible: visible, range: .week, targetKg: 76, now: referenceNow)
        XCTAssertTrue(plot.scale.showsTargetLine, "Precondition: this target/data combination must pass the 2.5x inclusion rule.")
        let targetLineKg = try XCTUnwrap(plot.targetLineKg, "showsTargetLine == true must carry a non-nil targetLineKg.")
        XCTAssertEqual(
            targetLineKg, 76, accuracy: 0.0001,
            "Catches: targetLineKg being derived from the scale bounds instead of passing the original " +
                "targetKg through unchanged."
        )
    }

    func test_make_xDomain_matchesRangeDomainOfVisibleNotSamples_expectedFromSpec() throws {
        let referenceNow = try now()
        let recent = try sample(daysAgo: 2, kg: 70, from: referenceNow)
        let today = try sample(daysAgo: 0, kg: 71, from: referenceNow)
        let farHistory = try sample(daysAgo: 400, kg: 90, from: referenceNow)
        let visible = [recent, today]
        let plot = WeightChartCard.Plot.make(
            samples: [farHistory, recent, today], visible: visible, range: .week, targetKg: nil, now: referenceNow
        )

        let span = today.date.timeIntervalSince(recent.date)
        let proportional = span * WeightRange.domainPaddingFraction
        let expectedPad = max(proportional, WeightRange.minimumDomainPadding)

        XCTAssertEqual(
            recent.date.timeIntervalSince(plot.xDomain.lowerBound), expectedPad, accuracy: 1,
            "Spec: xDomain must be computed from the VISIBLE samples (2 recent entries spanning 2 days, " +
                "floored-padding both edges since count 2 < trailingHugMinimumCount 3), not the full samples " +
                "array which also holds a 400-day-old outlier. Catches: passing 'samples' instead of " +
                "'visible' into range.domain(visible:now:), which would anchor the domain hundreds of days " +
                "earlier than this hand-derived ~1.5-day-padded lower bound."
        )
        XCTAssertEqual(
            plot.xDomain.upperBound.timeIntervalSince(today.date), expectedPad, accuracy: 1,
            "Same hand-derived floored pad on the trailing edge, confirming the domain hugs the 2-sample " +
                "visible window rather than the far-history sample."
        )
    }
}
