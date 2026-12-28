import SwiftUI
import XCTest
@testable import Caloriest

final class ProfileSnapshotTests: SnapshotTestCase {

    func test_longName_wrapsInItsRow_andThePlanKeepsItsValues() async throws {
        try await seed(.full)
        let stored = await LocalData.shared.value(.profile)
        try await ProfileRepository().commitOnboarding(
            uid: uid,
            displayName: "Олександра-Вікторія Нечуй-Левицька-Кропивницька",
            profile: XCTUnwrap(stored),
            currentWeightKg: 84.2,
            today: .today()
        )

        try await expectSnapshot(ofScreen: NavigationStack { ProfileView(uid: uid) }, named: "profile-long-name")
    }

    func test_dailyTarget_namesItsWeight_andOffersTheLatestOne() async throws {
        try await expectSnapshot(of: dailyTargetEditor(), named: "daily-target-calculated")
    }

    func test_dailyTarget_showsTheMacrosItCalculated_nextToTheTypedOne() async throws {
        let editor = try await dailyTargetEditor()
        editor.switchMode(to: .custom)
        editor.setText("150", of: .protein)
        editor.leave(.protein)

        try await expectSnapshot(of: editor, named: "daily-target-one-typed-macro")
    }

    private func dailyTargetEditor() async throws -> DailyTargetEditorViewModel {
        try await seed(.full)
        let stored = await LocalData.shared.value(.profile)
        return try await DailyTargetEditorViewModel(
            profile: XCTUnwrap(stored),
            latestWeightKg: LocalData.shared.value(.latestWeight)?.kg,
            today: .today()
        )
    }

    private func expectSnapshot(of editor: DailyTargetEditorViewModel, named name: String, line: UInt = #line) async throws {
        try await expectSnapshot(
            ofSheet: DailyTargetEditorView(uid: uid, viewModel: editor),
            over: NavigationStack { ProfileView(uid: uid) },
            named: name,
            line: line
        )
    }
}
