import Foundation
@testable import Caloriest

final nonisolated class MockProfileRepository: ProfileRepositoryProtocol {

    var updateDailyTargetError: Error?
    private(set) var updateDailyTargetCallCount = 0
    private(set) var updateDailyTargetLastUid: String?
    private(set) var updateDailyTargetLastDailyKcal: Int?
    private(set) var updateDailyTargetLastMacrosG: MacroTargetsG?
    private(set) var updateDailyTargetLastMacroSplit: MacroSplit?

    private(set) var resetDailyTargetUids: [String] = []
    private(set) var updatedPlans: [(uid: String, plan: UserPlan, resetsDailyTarget: Bool)] = []

    func commitOnboarding(
        uid: String,
        displayName: String?,
        profile: PrivateProfile,
        currentWeightKg: Double,
        today: CalendarDay
    ) async throws {}

    func updateDailyTarget(
        uid: String,
        dailyKcal: Int,
        macrosG: MacroTargetsG,
        macroSplit: MacroSplit
    ) async throws {
        updateDailyTargetCallCount += 1
        updateDailyTargetLastUid = uid
        updateDailyTargetLastDailyKcal = dailyKcal
        updateDailyTargetLastMacrosG = macrosG
        updateDailyTargetLastMacroSplit = macroSplit
        if let updateDailyTargetError {
            throw updateDailyTargetError
        }
    }

    func resetDailyTarget(uid: String) async throws {
        resetDailyTargetUids.append(uid)
    }

    func updatePlan(uid: String, plan: UserPlan, resetsDailyTarget: Bool) {
        updatedPlans.append((uid, plan, resetsDailyTarget))
    }
}
