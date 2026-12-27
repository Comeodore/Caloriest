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
}
