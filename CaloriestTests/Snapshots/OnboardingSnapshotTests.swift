import SwiftUI
import XCTest
@testable import Caloriest

final class OnboardingSnapshotTests: SnapshotTestCase {

    override func tearDown() async throws {
        OnboardingProgressStore(uid: uid).clear()
        try await super.tearDown()
    }

    func test_revealForLose_showsTheTargetThePaceAndTheMacrosAboveTheButton() async throws {
        let draft = OnboardingDraftViewModel()
        draft.sex = .male
        draft.birthYear = 1993
        draft.heightCm = 180
        draft.currentKg = 84.2
        draft.activity = .moderate
        draft.goal = .lose
        draft.targetKg = 78
        draft.paceFraction = 0.15
        OnboardingProgressStore(uid: uid).save(.init(answers: draft.answers, steps: OnboardingStep.allCases))

        try await expectSnapshot(ofScreen: OnboardingFlowView(uid: uid), named: "reveal-lose")
    }
}
