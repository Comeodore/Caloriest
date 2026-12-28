import XCTest
@testable import Caloriest

@MainActor
final class BodyMeasurementsTests: BaseTestCase {

    private func day(_ number: Int) -> CalendarDay {
        CalendarDay(year: 2026, month: 8, day: number)
    }

    private var records: [BodyMeasurements] {
        [
            BodyMeasurements(day: day(1), values: [.waist: 95, .hips: 104, .calfLeft: 38.5]),
            BodyMeasurements(day: day(8), values: [.waist: 93]),
            BodyMeasurements(day: day(15), values: [.hips: 105, .neck: 39]),
            BodyMeasurements(day: day(22), values: [.waist: 92])
        ]
    }

    func test_change_isAgainstTheEarlierDayThatLastHadTheMeasurement() {
        XCTAssertEqual(records.change(of: .waist, on: day(22)), -1, "92 after the 93 of the 8th: the 15th had no waist.")
        XCTAssertEqual(records.change(of: .waist, on: day(8)), -2, "93 after 95: a later day does not count.")
        XCTAssertEqual(records.change(of: .hips, on: day(15)), 1)
    }

    func test_change_isAbsent_withoutAnEarlierValue_andOnADayWithoutTheMeasurement() {
        XCTAssertNil(records.change(of: .waist, on: day(1)))
        XCTAssertNil(records.change(of: .neck, on: day(15)))
        XCTAssertNil(records.change(of: .hips, on: day(22)))
    }

    func test_samples_areTheDaysThatHaveTheMeasurement_oldestFirst() {
        let waist = records.samples(of: .waist)

        XCTAssertEqual(waist.map(\.day), [day(1), day(8), day(22)])
        XCTAssertEqual(waist.map(\.value), [95, 93, 92])
        XCTAssertEqual(records.samples(of: .chest), [])
    }
}
