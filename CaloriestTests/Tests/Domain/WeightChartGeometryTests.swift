import XCTest
@testable import Caloriest

@MainActor
final class WeightChartGeometryTests: BaseTestCase {

    private static let day: TimeInterval = 86400

    private func date(_ days: Double, plus seconds: TimeInterval = 0) -> Date {
        TestDates.fixedNow.addingTimeInterval(days * Self.day + seconds)
    }

    private func points(_ kg: [Double], from firstDay: Int = 0) -> [WeightChartGeometry.Point] {
        kg.enumerated().map { index, kg in
            WeightChartGeometry.Point(id: "day \(firstDay + index)", date: date(Double(firstDay + index)), kg: kg)
        }
    }

    private func ticks(_ kg: [Double]) -> [WeightChartGeometry.Tick] {
        kg.map { WeightChartGeometry.Tick(kg: $0, text: "\(Int($0))", opacity: 1) }
    }

    private func labels(_ days: [Double]) -> [WeightChartGeometry.DateLabel] {
        days.map { WeightChartGeometry.DateLabel(date: date($0), text: "\(Int($0))", opacity: 1) }
    }

    private func makeGeometry(
        points: [WeightChartGeometry.Point],
        yDomain: ClosedRange<Double> = 80...90,
        days: ClosedRange<Double> = 0...10,
        peakKg: Double = 88,
        ticks: [WeightChartGeometry.Tick] = [],
        tickWidth: Double = 14,
        dateLabels: [WeightChartGeometry.DateLabel] = [],
        targetKg: Double? = nil,
        targetOpacity: Double = 0,
        symbolOpacity: Double = 1,
        latestOpacity: Double = 1
    ) -> WeightChartGeometry {
        WeightChartGeometry(
            points: points,
            yDomain: yDomain,
            xDomain: date(days.lowerBound)...date(days.upperBound),
            peakKg: peakKg,
            ticks: ticks,
            tickWidth: tickWidth,
            dateLabels: dateLabels,
            targetKg: targetKg,
            targetOpacity: targetOpacity,
            symbolOpacity: symbolOpacity,
            latestOpacity: latestOpacity
        )
    }

    private func movement(
        from shown: WeightChartGeometry,
        to target: WeightChartGeometry
    ) -> (start: WeightChartGeometry, end: WeightChartGeometry) {
        let start = shown.start(towards: target)
        return (start, target.end(from: start))
    }

    private func assertNumbers(
        _ actual: [Double],
        _ expected: [Double],
        _ message: String = "",
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(actual.count, expected.count, message, file: file, line: line)
        for (number, wanted) in zip(actual, expected) {
            XCTAssertEqual(number, wanted, accuracy: 0.0001, message, file: file, line: line)
        }
    }

    private func assertDate(
        _ actual: Date?,
        _ expected: Date,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        let actual = try XCTUnwrap(actual, file: file, line: line)
        XCTAssertEqual(actual.timeIntervalSince(expected), 0, accuracy: 0.001, file: file, line: line)
    }

    func test_moved_halfway_everyNumberIsTheMiddle() throws {
        let start = makeGeometry(
            points: points([80]),
            yDomain: 78...82,
            days: 0...10,
            peakKg: 80,
            tickWidth: 14,
            targetKg: 76,
            targetOpacity: 1,
            symbolOpacity: 1,
            latestOpacity: 0
        )
        let end = makeGeometry(
            points: [.init(id: "day 0", date: date(2), kg: 86)],
            yDomain: 84...90,
            days: 4...20,
            peakKg: 86,
            tickWidth: 20,
            targetKg: 78,
            targetOpacity: 0,
            symbolOpacity: 0,
            latestOpacity: 1
        )

        let half = start.moved(towards: end, by: 0.5)

        assertNumbers(half.points.map(\.kg), [83])
        try assertDate(half.points.first?.date, date(1))
        assertNumbers([half.yDomain.lowerBound, half.yDomain.upperBound], [81, 86])
        try assertDate(half.xDomain.lowerBound, date(2))
        try assertDate(half.xDomain.upperBound, date(15))
        XCTAssertEqual(half.peakKg, 83, accuracy: 0.0001)
        XCTAssertEqual(half.tickWidth, 17, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(half.targetKg), 77, accuracy: 0.0001)
        assertNumbers([half.targetOpacity, half.symbolOpacity, half.latestOpacity], [0.5, 0.5, 0.5])
    }

    func test_moved_aQuarter_isAStraightMix() {
        let start = makeGeometry(points: points([80]), yDomain: 78...82, peakKg: 80, targetOpacity: 0, symbolOpacity: 1)
        let end = makeGeometry(points: points([86]), yDomain: 84...90, peakKg: 86, targetOpacity: 1, symbolOpacity: 0)

        let quarter = start.moved(towards: end, by: 0.25)

        assertNumbers(quarter.points.map(\.kg), [81.5])
        assertNumbers([quarter.yDomain.lowerBound, quarter.yDomain.upperBound], [79.5, 84])
        assertNumbers([quarter.peakKg, quarter.targetOpacity, quarter.symbolOpacity], [81.5, 0.25, 0.75])
    }

    func test_moved_byZero_isTheStart() {
        let start = makeGeometry(points: points([80, 81]), ticks: ticks([80]), targetKg: 76, targetOpacity: 1)
        let end = makeGeometry(points: points([80, 86]), ticks: ticks([80]), targetKg: 78, targetOpacity: 1)

        XCTAssertEqual(start.moved(towards: end, by: 0), start)
    }

    func test_moved_byOneOrMore_isExactlyTheEnd() {
        let start = makeGeometry(points: points([80.1]), yDomain: 78...82)
        let end = makeGeometry(points: points([86.3]), yDomain: 84...90)

        XCTAssertEqual(start.moved(towards: end, by: 1), end)
        XCTAssertEqual(start.moved(towards: end, by: 1.2), end)
    }

    func test_moved_betweenDifferentPointCounts_isTheEnd() {
        let start = makeGeometry(points: points([80]))
        let end = makeGeometry(points: points([80, 86]))

        XCTAssertEqual(start.moved(towards: end, by: 0.5), end)
    }

    func test_labels_theLeavingOneIsGoneBeforeTheComingOneAppears() {
        let shown = makeGeometry(points: points([80]), ticks: ticks([80]), dateLabels: labels([1]))
        let target = makeGeometry(points: points([80]), ticks: ticks([90]), dateLabels: labels([2]))
        let (start, end) = movement(from: shown, to: target)
        let expected: [(fraction: Double, leaving: Double, coming: Double)] = [
            (0, 1, 0),
            (0.175, 0.5, 0),
            (0.35, 0, 0),
            (0.5, 0, 0),
            (0.65, 0, 0),
            (0.825, 0, 0.5),
            (1, 0, 1)
        ]

        for (fraction, leaving, coming) in expected {
            let moved = start.moved(towards: end, by: fraction)
            assertNumbers(moved.ticks.map(\.opacity), [leaving, coming], "ticks at \(fraction)")
            assertNumbers(moved.dateLabels.map(\.opacity), [leaving, coming], "dates at \(fraction)")
        }
    }

    func test_labels_onBothSides_stayWholeAllTheWay() {
        let shown = makeGeometry(points: points([80]), ticks: ticks([80, 85]), dateLabels: labels([1, 2]))
        let target = makeGeometry(points: points([80]), ticks: ticks([85, 90]), dateLabels: labels([2, 3]))
        let (start, end) = movement(from: shown, to: target)

        for fraction in stride(from: 0, through: 1, by: 0.125) {
            let moved = start.moved(towards: end, by: fraction)
            XCTAssertEqual(moved.ticks.first { $0.id == "85" }?.opacity, 1, "tick at \(fraction)")
            XCTAssertEqual(moved.dateLabels.first { $0.text == "2" }?.opacity, 1, "date at \(fraction)")
        }
    }

    func test_start_aKnownPointKeepsItsPlace() {
        let shown = makeGeometry(points: points([86, 85, 84]))
        let target = makeGeometry(points: points([86, 85, 88]))

        XCTAssertEqual(shown.start(towards: target).points, shown.points)
    }

    func test_start_aNewPoint_isABudOfThePointBeforeIt() throws {
        let shown = makeGeometry(points: points([86, 84]))
        let target = makeGeometry(points: points([86, 84, 88]))

        let start = shown.start(towards: target)

        XCTAssertEqual(start.points.map(\.id), ["day 0", "day 1", "day 2"])
        assertNumbers(start.points.map(\.kg), [86, 84, 84])
        try assertDate(start.points.last?.date, date(1, plus: 60))
    }

    func test_start_aNewPointBetweenTwoOthers_startsOnTheEarlierOne() throws {
        let all = points([86, 90, 84])
        let shown = makeGeometry(points: [all[0], all[2]])
        let target = makeGeometry(points: all)

        let start = shown.start(towards: target)

        assertNumbers(start.points.map(\.kg), [86, 86, 84])
        try assertDate(start.points[1].date, date(0, plus: 60))
    }

    func test_start_aNewFirstPoint_isABudOfTheFirstShownPoint() throws {
        let all = points([90, 86, 84])
        let shown = makeGeometry(points: [all[1], all[2]])
        let target = makeGeometry(points: all)

        let start = shown.start(towards: target)

        XCTAssertEqual(start.points.map(\.id), ["day 0", "day 1", "day 2"])
        assertNumbers(start.points.map(\.kg), [86, 86, 84])
        try assertDate(start.points.first?.date, date(1, plus: -60))
    }

    func test_start_withoutAnyPoint_isTheEnd() {
        let target = makeGeometry(points: points([84]), ticks: ticks([84]), dateLabels: labels([0]))

        XCTAssertEqual(makeGeometry(points: []).start(towards: target), target)
    }

    func test_start_keepsTheShownScale() {
        let shown = makeGeometry(points: points([84]), yDomain: 83...87, days: 0...7, peakKg: 86, tickWidth: 14)
        let target = makeGeometry(points: points([88]), yDomain: 84...89, days: 1...8, peakKg: 88, tickWidth: 20)

        let start = shown.start(towards: target)

        XCTAssertEqual(start.yDomain, shown.yDomain)
        XCTAssertEqual(start.xDomain, shown.xDomain)
        XCTAssertEqual(start.peakKg, 86)
        XCTAssertEqual(start.tickWidth, 14)
    }

    func test_startAndEnd_haveTheSameMarksInTheSameOrder() {
        let shown = makeGeometry(points: points([80]), ticks: ticks([80, 85]), dateLabels: labels([1, 2]))
        let target = makeGeometry(points: points([80]), ticks: ticks([85, 90]), dateLabels: labels([2, 3]))

        let (start, end) = movement(from: shown, to: target)

        XCTAssertEqual(start.ticks.map(\.id), ["80", "85", "90"])
        XCTAssertEqual(end.ticks.map(\.id), start.ticks.map(\.id))
        assertNumbers(start.ticks.map(\.opacity), [1, 1, 0])
        assertNumbers(end.ticks.map(\.opacity), [0, 1, 1])
        XCTAssertEqual(start.dateLabels.map(\.text), ["1", "2", "3"])
        XCTAssertEqual(end.dateLabels.map(\.id), start.dateLabels.map(\.id))
        assertNumbers(start.dateLabels.map(\.opacity), [1, 1, 0])
        assertNumbers(end.dateLabels.map(\.opacity), [0, 1, 1])
    }

    func test_target_thatAppears_fadesInOnItsPlace() throws {
        let shown = makeGeometry(points: points([80]))
        let target = makeGeometry(points: points([80]), targetKg: 78, targetOpacity: 1)
        let (start, end) = movement(from: shown, to: target)

        for fraction in [0, 0.5, 1] {
            let moved = start.moved(towards: end, by: fraction)
            XCTAssertEqual(try XCTUnwrap(moved.targetKg), 78, accuracy: 0.0001)
            XCTAssertEqual(moved.targetOpacity, fraction, accuracy: 0.0001)
        }
    }

    func test_target_thatLeaves_fadesOutOnItsPlace() throws {
        let shown = makeGeometry(points: points([80]), targetKg: 78, targetOpacity: 1)
        let target = makeGeometry(points: points([80]))
        let (start, end) = movement(from: shown, to: target)

        for fraction in [0, 0.5, 1] {
            let moved = start.moved(towards: end, by: fraction)
            XCTAssertEqual(try XCTUnwrap(moved.targetKg), 78, accuracy: 0.0001)
            XCTAssertEqual(moved.targetOpacity, 1 - fraction, accuracy: 0.0001)
        }
    }

    func test_shownTicks_insideTheDomain_areUnchanged() {
        let inside = ticks([80, 85, 90])

        XCTAssertEqual(makeGeometry(points: [], yDomain: 80...90, ticks: inside).shownTicks, inside)
    }

    func test_shownTicks_outsideTheDomain_arePinnedToTheEdgeAndFade() {
        let shown = makeGeometry(points: [], yDomain: 80...90, ticks: ticks([79.25, 90.75])).shownTicks

        assertNumbers(shown.map(\.kg), [80, 90])
        assertNumbers(shown.map(\.opacity), [0.5, 0.5])
    }

    func test_shownTicks_theEdgeFadeMultipliesTheOwnOpacity() {
        let tick = WeightChartGeometry.Tick(kg: 90.75, text: "91", opacity: 0.5)

        let shown = makeGeometry(points: [], yDomain: 80...90, ticks: [tick]).shownTicks

        assertNumbers(shown.map(\.opacity), [0.25])
    }

    func test_shownTicks_tooFarOutsideOrInvisible_areNotShown() {
        let hidden = WeightChartGeometry.Tick(kg: 85, text: "85", opacity: 0)
        let geometry = makeGeometry(points: [], yDomain: 80...90, ticks: ticks([70, 78.5, 91.5, 95]) + [hidden])

        XCTAssertEqual(geometry.shownTicks, [])
    }

    func test_shownDateLabels_areVisibleOnesInsideTheDates() {
        let hidden = WeightChartGeometry.DateLabel(date: date(5), text: "hidden", opacity: 0)
        let geometry = makeGeometry(points: [], days: 1...10, dateLabels: labels([0, 1, 4, 10, 11]) + [hidden])

        XCTAssertEqual(geometry.shownDateLabels.map(\.text), ["1", "4", "10"])
    }

    func test_trimmed_keepsThePointsInside_andTwoOnEachSide() {
        let geometry = makeGeometry(points: points(Array(repeating: 80, count: 10)))

        let trimmed = geometry.trimmed(to: date(4)...date(5))

        XCTAssertEqual(trimmed.points.map(\.id), ["day 2", "day 3", "day 4", "day 5", "day 6", "day 7"])
    }

    func test_trimmed_nearTheEnds_keepsWhatThereIs() {
        let geometry = makeGeometry(points: points([80, 81, 82, 83]))

        XCTAssertEqual(geometry.trimmed(to: date(1)...date(2)), geometry)
        XCTAssertEqual(geometry.trimmed(to: date(-5)...date(20)), geometry)
    }

    func test_trimmed_afterTheLastPoint_keepsTheLastTwo() {
        let geometry = makeGeometry(points: points([80, 81, 82, 83]))

        XCTAssertEqual(geometry.trimmed(to: date(10)...date(12)).points.map(\.id), ["day 2", "day 3"])
    }

    func test_trimmed_keepsAtLeastTheTwoNearestOnEachSide_andEverythingInside() {
        let all = points([80, 80, 80, 80]) + points([80, 80, 80, 80], from: 10)
        let geometry = makeGeometry(points: all)
        let cases: [(period: ClosedRange<Double>, needed: [String])] = [
            (5...6, ["day 2", "day 3", "day 10", "day 11"]),
            (3...10, ["day 1", "day 2", "day 3", "day 10", "day 11", "day 12"]),
            (-5 ... -4, ["day 0", "day 1"])
        ]

        for (period, needed) in cases {
            let kept = geometry.trimmed(to: date(period.lowerBound)...date(period.upperBound)).points.map(\.id)
            XCTAssertTrue(Set(needed).isSubset(of: kept), "\(period): \(kept)")
            XCTAssertEqual(kept, all.map(\.id).filter(kept.contains), "\(period): the order")
        }
    }

    func test_trimmed_withoutPoints_isEmpty() {
        XCTAssertEqual(makeGeometry(points: []).trimmed(to: date(0)...date(1)).points, [])
    }

    func test_todaysWeightChanges_onlyTheLastPointMoves_togetherWithTheScale() {
        let shown = makeGeometry(points: points([86, 85, 84]), yDomain: 83...87, ticks: ticks([83, 84, 85, 86, 87]))
        let target = makeGeometry(points: points([86, 85, 88]), yDomain: 84...89, ticks: ticks([84, 86, 88]))
        let (start, end) = movement(from: shown, to: target)
        let expected: [(fraction: Double, kg: Double, lowest: Double, highest: Double)] = [
            (0, 84, 83, 87),
            (0.25, 85, 83.25, 87.5),
            (0.5, 86, 83.5, 88),
            (0.75, 87, 83.75, 88.5),
            (1, 88, 84, 89)
        ]

        for (fraction, kg, lowest, highest) in expected {
            let moved = start.moved(towards: end, by: fraction)
            assertNumbers(moved.points.map(\.kg), [86, 85, kg], "at \(fraction)")
            XCTAssertEqual(moved.points.map(\.date), shown.points.map(\.date), "at \(fraction)")
            assertNumbers([moved.yDomain.lowerBound, moved.yDomain.upperBound], [lowest, highest], "at \(fraction)")
        }
        let half = start.moved(towards: end, by: 0.5)
        XCTAssertEqual(half.ticks.map(\.id), ["83", "84", "85", "86", "87", "88"])
        assertNumbers(half.ticks.map(\.opacity), [0, 1, 0, 1, 0, 0])
    }

    func test_aNewDay_growsOutOfThePreviousPoint() throws {
        let shown = makeGeometry(points: points([86, 85, 84]), days: 0...2)
        let target = makeGeometry(points: points([86, 85, 84, 88]), days: 1...3)
        let (start, end) = movement(from: shown, to: target)

        let first = start.moved(towards: end, by: 0)
        assertNumbers(first.points.map(\.kg), [86, 85, 84, 84])
        try assertDate(first.points.last?.date, date(2, plus: 60))

        let half = start.moved(towards: end, by: 0.5)
        assertNumbers(half.points.map(\.kg), [86, 85, 84, 86])
        try assertDate(half.points.last?.date, date(2, plus: 43230))

        XCTAssertEqual(start.moved(towards: end, by: 1).points, target.points)
    }

    func test_aChangeDuringAMovement_goesOnFromWhatIsOnTheScreen() {
        let (start, end) = movement(
            from: makeGeometry(points: points([86, 84]), yDomain: 80...90),
            to: makeGeometry(points: points([86, 88]), yDomain: 82...94)
        )
        let onScreen = start.moved(towards: end, by: 0.5)

        let next = movement(from: onScreen, to: makeGeometry(points: points([86, 90]), yDomain: 84...96))

        let first = next.start.moved(towards: next.end, by: 0)
        assertNumbers(first.points.map(\.kg), [86, 86])
        assertNumbers([first.yDomain.lowerBound, first.yDomain.upperBound], [81, 92])
        assertNumbers(next.start.moved(towards: next.end, by: 0.5).points.map(\.kg), [86, 88])
    }
}
