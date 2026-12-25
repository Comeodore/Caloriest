import XCTest
@testable import Caloriest

@MainActor
final class RingFaceTests: BaseTestCase {

    private let card = RingFace(
        calories: .init(radius: 60, stroke: 12, sweep: 0.4),
        protein: .init(radius: 44, stroke: 8, sweep: 0.3),
        fat: .init(radius: 34, stroke: 8, sweep: 0.2),
        carbs: .init(radius: 24, stroke: 8, sweep: 0)
    )

    private func dayCard(eaten: Double) -> RingFace {
        MorphingRing(
            totals: CachedMacros(kcal: eaten, p: 0, f: 0, c: 0),
            goal: CachedMacros(kcal: 2000, p: 150, f: 67, c: 200),
            expanded: false,
            size: 128
        ).face
    }

    private func flight(eaten: Double, at progress: Double) -> RingFace.Ring {
        dayCard(eaten: eaten).grown(fromMark: .mark, progress: progress).calories
    }

    private func assertIsTheMark(_ ring: RingFace.Ring, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(ring.radius, 43.1641, accuracy: 0.0001, "340 of 1024, in 130", file: file, line: line)
        XCTAssertEqual(ring.stroke, 15.2344, accuracy: 0.0001, "120 of 1024, in 130", file: file, line: line)
        XCTAssertEqual(ring.sweep, 0.64, accuracy: 0.0001, file: file, line: line)
        XCTAssertEqual(ring.startDegrees, -88, accuracy: 0.0001, file: file, line: line)
        XCTAssertEqual(ring.opacity, 1, file: file, line: line)
    }

    private func assertOnlyCaloriesAreSeen(_ face: RingFace, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual([face.protein, face.fat, face.carbs].map(\.opacity), [0, 0, 0], file: file, line: line)
    }

    func test_mark_isTheSharedLaunchMark() {
        let face = RingFace.mark(.mark)

        assertIsTheMark(face.calories)
        assertOnlyCaloriesAreSeen(face)
        XCTAssertEqual(face.markShare, 1)
    }

    func test_grown_atTheStart_looksLikeTheMark() {
        let face = card.grown(fromMark: .mark, progress: 0)

        assertIsTheMark(face.calories)
        assertOnlyCaloriesAreSeen(face)
        XCTAssertEqual(face.markShare, 1)
    }

    func test_grown_halfway_isTheMiddleOfTheMarkAndTheCard() {
        let face = card.grown(fromMark: .mark, progress: 0.5)

        XCTAssertEqual(face.calories.radius, 51.5820, accuracy: 0.0001)
        XCTAssertEqual(face.calories.stroke, 13.6172, accuracy: 0.0001)
        XCTAssertEqual(face.calories.sweep, 0.5137, accuracy: 0.0001, "0.64 - 0.24 x 0.5 / 0.95")
        XCTAssertEqual(face.protein.opacity, 0.5, accuracy: 0.0001)
        XCTAssertEqual(face.markShare, 0.5, accuracy: 0.0001)
    }

    func test_grown_atTheEnd_isTheRingOfTheCard() {
        XCTAssertEqual(card.grown(fromMark: .mark, progress: 1), card)
    }

    func test_flight_radiusDiameterAndStroke_areLinear() {
        let expected: [(progress: Double, radius: Double, diameter: Double, stroke: Double)] = [
            (0, 43.1641, 101.5625, 15.2344),
            (0.5, 47.0820, 112.7813, 18.6172),
            (1, 51, 124, 22)
        ]
        for (progress, radius, diameter, stroke) in expected {
            let ring = flight(eaten: 800, at: progress)
            XCTAssertEqual(ring.radius, radius, accuracy: 0.0001, "at \(progress)")
            XCTAssertEqual(ring.radius * 2 + ring.stroke, diameter, accuracy: 0.0001, "at \(progress)")
            XCTAssertEqual(ring.stroke, stroke, accuracy: 0.0001, "at \(progress)")
        }
    }

    func test_flight_arcLength_onAPartlyEatenAnEmptyAndAFullDay() {
        let expected: [(eaten: Double, start: Double, middle: Double, end: Double)] = [
            (800, 0.64, 0.5137, 0.40),
            (0, 0.64, 0.3032, 0),
            (2000, 0.64, 0.8295, 1)
        ]
        for (eaten, start, middle, end) in expected {
            XCTAssertEqual(flight(eaten: eaten, at: 0).sweep, start, accuracy: 0.0001, "\(eaten) kcal")
            XCTAssertEqual(flight(eaten: eaten, at: 0.5).sweep, middle, accuracy: 0.0001, "\(eaten) kcal")
            XCTAssertEqual(flight(eaten: eaten, at: 1).sweep, end, accuracy: 0.0001, "\(eaten) kcal")
        }
    }

    func test_flight_arcLength_hasArrivedBeforeTheRingStops() {
        for eaten in [0.0, 200, 500, 800, 1500, 1800, 2000] {
            for progress in [0.95, 0.96, 0.99, 1] {
                XCTAssertEqual(
                    flight(eaten: eaten, at: progress).sweep,
                    eaten / 2000,
                    accuracy: 1e-9,
                    "\(eaten) kcal at \(progress)"
                )
            }
        }
    }

    func test_flight_arcLength_onlyMovesTowardsTheTarget_andNeverPassesIt() {
        for target in [0, 0.1, 0.25, 0.4, 0.75, 0.9, 1] {
            let lengths = (0...200).map { flight(eaten: target * 2000, at: Double($0) / 200).sweep }
            let grows = target > 0.64
            for (earlier, later) in zip(lengths, lengths.dropFirst()) {
                let step = grows ? later - earlier : earlier - later
                XCTAssertGreaterThanOrEqual(step, -1e-9, "target \(target)")
            }
            for length in lengths {
                XCTAssertGreaterThanOrEqual(length, min(target, 0.64) - 1e-9, "target \(target)")
                XCTAssertLessThanOrEqual(length, max(target, 0.64) + 1e-9, "target \(target)")
            }
        }
    }

    func test_flight_theArcAlwaysStartsAtTheSamePlace() {
        for progress in [0, 0.25, 0.5, 0.95, 1] {
            XCTAssertEqual(flight(eaten: 800, at: progress).startDegrees, -88, accuracy: 0.0001, "at \(progress)")
        }
    }

    func test_flight_onAnEmptyDay_theLineThinsOverTheLastBitOfTheArc() {
        let expected: [(progress: Double, thickness: Double)] = [
            (0, 1),
            (0.5, 1),
            (0.93, 1),
            (0.94109375, 0.5),
            (0.95, 0),
            (0.97, 0)
        ]
        for (progress, thickness) in expected {
            XCTAssertEqual(flight(eaten: 0, at: progress).arcThickness, thickness, accuracy: 0.0001, "at \(progress)")
        }
    }

    func test_flight_onAnyOtherDay_theLineKeepsItsThickness() {
        for eaten in [10.0, 200, 800, 2000] {
            for step in 0...100 {
                XCTAssertEqual(flight(eaten: eaten, at: Double(step) / 100).arcThickness, 1, "\(eaten) kcal at \(step) %")
            }
        }
    }

    func test_settled_isDoneAtNinetyFivePercent() {
        let expected: [(progress: Double, settled: Double)] = [
            (0, 0),
            (0.5, 0.526316),
            (0.95, 1),
            (1, 1),
            (1.5, 1)
        ]
        for (progress, settled) in expected {
            XCTAssertEqual(RingFace.settled(at: progress), settled, accuracy: 0.000001, "at \(progress)")
        }
    }

    func test_settled_beforeTheStart_isZero() {
        XCTAssertEqual(RingFace.settled(at: -0.1), 0, accuracy: 0.000001)
    }
}
