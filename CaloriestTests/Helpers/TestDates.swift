import XCTest
@testable import Caloriest

enum TestDates {

    static let dob1970 = Date(timeIntervalSince1970: 0)

    static let fixedNow = Date(timeIntervalSince1970: 1_748_563_200)

    static func dateOfBirth(age: Int) throws -> Date {
        let birthday = try XCTUnwrap(AppCalendar.shared.date(byAdding: .year, value: -age, to: Date()))
        return try XCTUnwrap(AppCalendar.shared.date(byAdding: .day, value: -30, to: birthday))
    }
}
