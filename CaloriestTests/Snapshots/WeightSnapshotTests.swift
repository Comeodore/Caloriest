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

    func test_openedSections_showTheWeightsAndTheMeasurements_dayByDay() async throws {
        try await seed(.full)

        try await expectSnapshot(ofScreen: NavigationStack { WeightView(uid: uid) }, named: "sections-open") { window in
            try await self.tapButton("History", in: window)
            try await self.tapButton("Measurements", in: window)
            await self.scrollToTheEnd(in: window)
        }
    }

    func test_measurementsOfOneDay_standUnderThePartsOfTheBody_withTheirChanges() async throws {
        try await seed(.full)
        let day = MeasurementsDayView(
            uid: uid,
            day: .today().adding(days: -2),
            deletions: MeasurementsDeletionCoordinator(),
            openedKind: .constant(nil),
            isSheetOpen: .constant(false)
        )

        try await expectSnapshot(ofScreen: NavigationStack { day }, named: "measurements-day")
    }

    func test_measurementOfOneKind_drawsItsTrendAndHistory() async throws {
        try await seed(.full)
        let waist = MeasurementDetailView(uid: uid, kind: .waist, deletions: MeasurementsDeletionCoordinator(), isSheetOpen: .constant(false))

        try await expectSnapshot(ofScreen: NavigationStack { waist }, named: "measurement-detail")
    }

    func test_measurementsSheet_showsTypedValues_andLastValuesAsHints() async throws {
        try await seed(.full)
        let vm = await MeasurementsViewModel(
            day: .today(),
            dayClock: DayClock(),
            records: LocalData.shared.value(.measurements),
            deletions: MeasurementsDeletionCoordinator()
        )
        vm.setText("90.2", of: .waist)
        vm.setText("36.4", of: .bicepsRight)
        let sheet = MeasurementsSheet(uid: uid, viewModel: vm).presentationDetents([.large])

        try await expectSnapshot(ofSheet: sheet, over: MainTabView(uid: uid), named: "measurements-sheet")
    }

    private func scrollToTheEnd(in window: UIWindow) async {
        func list() -> UIScrollView? {
            window.descendants(of: UIScrollView.self).first { $0.contentSize.height > $0.bounds.height }
        }
        var end: CGFloat?
        await pollUntil(timeout: 10, pollInterval: 0.5) {
            guard let list = list() else { return false }
            let previousEnd = end
            end = list.contentSize.height + list.adjustedContentInset.bottom - list.bounds.height
            list.setContentOffset(CGPoint(x: 0, y: end ?? 0), animated: false)
            return end == previousEnd
        }
    }
}
