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
}
