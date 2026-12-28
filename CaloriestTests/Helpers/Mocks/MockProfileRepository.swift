import Foundation
@testable import Caloriest

final nonisolated class MockProfileRepository: ProfileRepositoryProtocol {

    var updateDailyTargetError: Error?
    private(set) var updateDailyTargetCallCount = 0
    private(set) var updateDailyTargetLastUid: String?
    private(set) var updateDailyTargetLastDailyKcal: Int?
    private(set) var updateDailyTargetLastMacrosG: MacroTargetsG?
    private(set) var updateDailyTargetLastMacroSplit: MacroSplit?

    private(set) var calculatedTargets: [(uid: String, forKg: Double)] = []
    private(set) var updatedPlans: [(uid: String, plan: UserPlan, calculatedForKg: Double?, resetsDailyTarget: Bool)] = []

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

    func useCalculatedTarget(uid: String, forKg: Double) async throws {
        calculatedTargets.append((uid, forKg))
    }

    func updatePlan(uid: String, plan: UserPlan, calculatedForKg: Double?, resetsDailyTarget: Bool) {
        updatedPlans.append((uid, plan, calculatedForKg, resetsDailyTarget))
    }
}
