import CaloriestStore
import Foundation
import OSLog

protocol ProfileRepositoryProtocol {
    func commitOnboarding(
        uid: String,
        displayName: String?,
        profile: PrivateProfile,
        currentWeightKg: Double,
        today: CalendarDay
    ) async throws
    func updateDailyTarget(
        uid: String,
        dailyKcal: Int,
        macrosG: MacroTargetsG,
        macroSplit: MacroSplit
    ) async throws
    func resetDailyTarget(uid: String) async throws
    func updatePlan(uid: String, plan: UserPlan, resetsDailyTarget: Bool)
}

nonisolated enum ProfileAnswer: Equatable {
    case notDownloadedYet
    case missing
    case found
}

struct ProfileRepository: ProfileRepositoryProtocol {
    nonisolated static let logger: Logger = .caloriest(.repositoryProfile)

    let data: LocalData

    nonisolated init(data: LocalData = .shared) {
        self.data = data
    }

    func commitOnboarding(
        uid: String,
        displayName: String?,
        profile: PrivateProfile,
        currentWeightKg: Double,
        today: CalendarDay
    ) async throws {
        var named = profile
        named.displayName = displayName?.trimmedNonEmpty
        guard let target = named.target(weightKg: currentWeightKg, on: today) else {
            throw ProfileError.noTarget
        }
        let row = named.row
        try await data.write(.profile) { store in
            try await store.finishOnboarding(row, weightKg: currentWeightKg, target: target.row, today: today.row)
        }
    }

    func updateDailyTarget(
        uid: String,
        dailyKcal: Int,
        macrosG: MacroTargetsG,
        macroSplit: MacroSplit
    ) async throws {
        let target = DayTarget(
            kcal: dailyKcal,
            macros: MacroGrams(protein: macrosG.protein, fat: macrosG.fat, carbs: macrosG.carbs)
        )
        let today = CalendarDay.today()
        try await data.write(.dailyTarget) { try await $0.setManualTarget(target.row, today: today.row) }
    }

    func resetDailyTarget(uid: String) async throws {
        guard var profile = await data.value(.profile) else { return }
        let today = CalendarDay.today()
        let known = profile.target(weightKg: nil, on: today)
        profile.manualDailyKcal = nil
        profile.manualMacrosG = nil
        profile.macroSplit = .default
        guard let calculated = await calculatedTarget(of: profile, on: today) ?? known else { return }
        try await data.write(.dailyTarget) { try await $0.clearManualTarget(calculated: calculated.row, today: today.row) }
    }

    func updatePlan(uid: String, plan: UserPlan, resetsDailyTarget: Bool) {
        Task {
            do {
                guard var profile = await data.value(.profile)?.applying(plan) else { return }
                let today = CalendarDay.today()
                if resetsDailyTarget {
                    profile.manualDailyKcal = nil
                    profile.manualMacrosG = nil
                    profile.macroSplit = .default
                }
                guard let target = await calculatedTarget(of: profile, on: today) else {
                    Self.logger.error("[Profile] updatePlan stopped: no weight to calculate the target from")
                    WriteFailureCenter.shared.report(.plan)
                    return
                }
                let row = profile.row
                try await data.write(.plan) { store in
                    try await store.updatePlan(row, clearsManualTarget: resetsDailyTarget, target: target.row, today: today.row)
                }
            } catch {
                Self.logger.error("[Profile] updatePlan failed: \(String(describing: error), privacy: .public)")
                WriteFailureCenter.shared.report(.plan)
            }
        }
    }

    func recordTarget(_ target: DayTarget, on today: CalendarDay) {
        Task {
            do {
                try await data.write(.dailyTarget) { try await $0.recordTarget(target.row, on: today.row) }
            } catch {
                Self.logger.error("[Profile] recordTarget failed: \(String(describing: error), privacy: .public)")
            }
        }
    }

    nonisolated func observeProfile() -> AsyncStream<ProfileAnswer> {
        data.store.stream(ScreenQuery.launchGate().map { gate in
            switch gate {
            case .notDownloadedYet: ProfileAnswer.notDownloadedYet
            case .needsOnboarding: ProfileAnswer.missing
            case .diary: ProfileAnswer.found
            }
        })
    }

    private func calculatedTarget(of profile: PrivateProfile, on day: CalendarDay) async -> DayTarget? {
        let weight = await data.value(.latestWeight)?.kg
        return profile.target(weightKg: weight, on: day)
    }
}

nonisolated enum ProfileError: Error {
    case noTarget
}
