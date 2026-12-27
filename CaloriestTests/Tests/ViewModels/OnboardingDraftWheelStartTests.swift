import XCTest
@testable import Caloriest

@MainActor
final class OnboardingDraftWheelStartTests: BaseTestCase {

    func test_startBody_fillsBothMissingValues() throws {
        let draft = OnboardingDraftViewModel()
        draft.heightCm = nil
        draft.currentKg = nil

        draft.startBodyIfMissing()

        XCTAssertEqual(try XCTUnwrap(draft.heightCm), 170, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(draft.currentKg), 70, accuracy: 0.0001)
    }

    func test_startBody_keepsBothValues() throws {
        let draft = OnboardingDraftViewModel()
        draft.heightCm = 182
        draft.currentKg = 84.2

        draft.startBodyIfMissing()

        XCTAssertEqual(try XCTUnwrap(draft.heightCm), 182, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(draft.currentKg), 84.2, accuracy: 0.0001)
    }

    func test_target_switchingTheGoalAndBack_keepsTheEarlierChoice() throws {
        let draft = makeDraft(goal: .lose, currentKg: 84, targetKg: 78)

        draft.goal = .gain
        XCTAssertEqual(try XCTUnwrap(draft.targetKg), 87, accuracy: 0.0001)

        draft.goal = .lose
        XCTAssertEqual(try XCTUnwrap(draft.targetKg), 78, accuracy: 0.0001)
    }

    func test_target_followsTheCurrentWeight_whenTheChoiceIsNoLongerAllowed() throws {
        let draft = makeDraft(goal: .lose, currentKg: 84, targetKg: 78)

        draft.currentKg = 76

        XCTAssertEqual(try XCTUnwrap(draft.targetKg), 71, accuracy: 0.0001)
    }

    func test_birthYear_setsTheFirstOfJanuary_andReadsBack() throws {
        let draft = OnboardingDraftViewModel()

        draft.birthYear = 1996

        let date = try XCTUnwrap(draft.dateOfBirth)
        let parts = AppCalendar.shared.dateComponents([.year, .month, .day], from: date)
        XCTAssertEqual(parts.year, 1996)
        XCTAssertEqual(parts.month, 1)
        XCTAssertEqual(parts.day, 1)
        XCTAssertEqual(draft.birthYear, 1996)
    }

    private func makeDraft(goal: Goal?, currentKg: Double?, targetKg: Double? = nil) -> OnboardingDraftViewModel {
        let draft = OnboardingDraftViewModel()
        draft.goal = goal
        draft.currentKg = currentKg
        draft.targetKg = targetKg
        return draft
    }

    func test_noTargetText_namesTheLimit_whenNoTargetIsLeft() {
        let draft = OnboardingDraftViewModel()
        draft.currentKg = 30
        draft.goal = .lose
        XCTAssertEqual(draft.noTargetText, "The lowest target is \(Quantity.kilograms(30))")

        draft.currentKg = 220
        draft.goal = .gain
        XCTAssertEqual(draft.noTargetText, "The highest target is \(Quantity.kilograms(220))")
    }
}
