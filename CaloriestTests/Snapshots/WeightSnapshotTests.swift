import SwiftUI
import XCTest
@testable import Caloriest

final class WeightSnapshotTests: SnapshotTestCase {

    func test_weightTab_drawsTheTrendAndTheTargetLine() async throws {
        try await seed(.full)
        let reminderTap = NotificationRouter()
        reminderTap.requestWeighIn()

        try await expectSnapshot(ofScreen: MainTabView(uid: uid).environment(reminderTap), named: "trend-with-target")
    }
}
