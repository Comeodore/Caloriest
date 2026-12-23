@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class LoggedDaysTests: OfflineFirestoreTestCase {

    private func loggedDays(ofTheMonthOf day: CalendarDay) async -> Set<CalendarDay> {
        let month = day.wholeMonth
        let answers = DiaryRepository(db: db).observeLoggedDays(uid: uid, from: month.lowerBound, through: month.upperBound)
        for await days in answers { return days }
        return []
    }

    private func log(_ days: String...) {
        for (index, day) in days.enumerated() {
            FirestorePaths.diary(db, uid).document("entry\(index)").setData(["day": day])
        }
    }

    func test_month_holdsItsFirstAndLastDay_andNothingOfTheNeighbours() async {
        log("2026-11-30", "2026-12-01", "2026-12-15", "2026-12-15", "2026-12-31", "2027-01-01")

        let days = await loggedDays(ofTheMonthOf: CalendarDay(year: 2026, month: 12, day: 22))

        XCTAssertEqual(days.map(\.iso).sorted(), ["2026-12-01", "2026-12-15", "2026-12-31"])
    }

    func test_monthWithoutFood_hasNoLoggedDays() async {
        log("2026-12-01")

        let days = await loggedDays(ofTheMonthOf: CalendarDay(year: 2026, month: 10, day: 5))

        XCTAssertTrue(days.isEmpty)
    }
}
