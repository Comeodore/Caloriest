@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class TargetHistoryStorageTests: FirestoreTestCase {

    private struct ProfileOfVersionOne: Codable {
        @DocumentID var id: String?
        var sex: Sex
        var dateOfBirth: Timestamp
        var heightCm: Double
        var activity: ActivityLevel
        var goal: Goal
        var targetKg: Double?
        var deficitPct: Double?
        var macroSplit: MacroSplit
        var manualDailyKcal: Int?
        var manualMacrosG: MacroTargetsG?
        @ServerTimestamp var updatedAt: Timestamp?
    }

    private func document(history: Any) -> [String: Any] {
        [
            "sex": "male",
            "dateOfBirth": Timestamp(date: TestDates.dob1970),
            "heightCm": 180.0,
            "activity": "moderate",
            "goal": "lose",
            "targetKg": 78.0,
            "deficitPct": -0.15,
            "macroSplit": ["p": 0.3, "f": 0.3, "c": 0.4],
            "targetHistory": history,
            "updatedAt": Timestamp(date: TestDates.dob1970)
        ]
    }

    private var readable: [String: Any] {
        ["2026-12-10": ["kcal": 2380, "p": 178.5, "f": 79.3, "c": 238.0]]
    }

    func test_theInstalledVersion_stillReadsAProfileWithHistory() throws {
        let old = try firestoreDecodeDict(document(history: readable), as: ProfileOfVersionOne.self)

        XCTAssertEqual(old.goal, .lose)
        XCTAssertEqual(old.targetKg, 78)
    }

    func test_theHistory_isRead() throws {
        let profile = try firestoreDecodeDict(document(history: readable), as: PrivateProfile.self)

        let target = profile.targetHistory?.target(on: CalendarDay(year: 2026, month: 12, day: 12))
        XCTAssertEqual(target?.kcal, 2380)
        XCTAssertEqual(target?.protein, 178.5)
    }

    func test_aBrokenHistory_neverMakesTheProfileUnreadable() throws {
        let broken: [Any] = [
            "text",
            7,
            [1, 2],
            ["2026-12-10": "text"],
            ["not a day": ["kcal": 2000, "p": 1, "f": 1, "c": 1]],
            ["2026-12-10": ["kcal": "many"]]
        ]
        for history in broken {
            let profile = try firestoreDecodeDict(document(history: history), as: PrivateProfile.self)
            XCTAssertEqual(profile.goal, .lose)
            XCTAssertNil(profile.targetHistory?.target(on: CalendarDay(year: 2026, month: 12, day: 12)))
        }
    }

    func test_oneBrokenDay_doesNotHideTheOthers() throws {
        var history = readable
        history["2026-12-11"] = "text"

        let profile = try firestoreDecodeDict(document(history: history), as: PrivateProfile.self)

        XCTAssertEqual(profile.targetHistory?.target(on: CalendarDay(year: 2026, month: 12, day: 12))?.kcal, 2380)
    }

    func test_aProfileWithoutHistory_isReadAsBefore() throws {
        var old = document(history: readable)
        old["targetHistory"] = nil

        XCTAssertNil(try firestoreDecodeDict(old, as: PrivateProfile.self).targetHistory)
    }
}
