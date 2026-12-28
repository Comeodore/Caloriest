import CaloriestStore
import Foundation
import OSLog

protocol ProfileRepositoryProtocol {
    func updateDailyTarget(
        uid: String,
        dailyKcal: Int,
        macrosG: MacroTargetsG,
        macroSplit: MacroSplit
    ) async throws
    func useCalculatedTarget(uid: String, forKg: Double) async throws
    func updatePlan(uid: String, plan: UserPlan, calculatedForKg: Double?, resetsDailyTarget: Bool)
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
        guard let calculated = named.calculatedTarget(forKg: currentWeightKg, on: today) else {
            throw ProfileError.noTarget
        }
        let row = named.row
        try await data.write(.profile) { store in
            try await store.finishOnboarding(row, weightKg: currentWeightKg, target: calculated.target.row, today: today.row)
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

    func useCalculatedTarget(uid: String, forKg: Double) async throws {
        let today = CalendarDay.today()
        guard let calculated = await data.value(.profile)?.calculatedTarget(forKg: forKg, on: today) else {
            throw ProfileError.noTarget
        }
        try await data.write(.dailyTarget) { try await $0.setCalculatedTarget(calculated.row, today: today.row) }
    }

    func updatePlan(uid: String, plan: UserPlan, calculatedForKg: Double?, resetsDailyTarget: Bool) {
        Task {
            do {
                guard let old = await data.value(.profile) else { return }
                let profile = old.applying(plan)
                let today = CalendarDay.today()
                let keepsTarget = !resetsDailyTarget && (old.manualDailyKcal != nil || old.hasSameFormulaInputs(as: profile))
                let calculated = keepsTarget
                    ? nil
                    : calculatedForKg.flatMap { profile.calculatedTarget(forKg: $0, on: today) }
                guard keepsTarget || calculated != nil else {
                    Self.logger.error("[Profile] updatePlan stopped: no weight to calculate the target for")
                    WriteFailureCenter.shared.report(.plan)
                    return
                }
                let row = profile.row
                try await data.write(.plan) { store in
                    try await store.updatePlan(row, calculated: calculated?.row, today: today.row)
                }
            } catch {
                Self.logger.error("[Profile] updatePlan failed: \(String(describing: error), privacy: .public)")
                WriteFailureCenter.shared.report(.plan)
            }
        }
    }

    func fillCalculationWeight() async {
        for await isMissing in data.store.stream(.lacksCalculationWeight()) where isMissing {
            let today = CalendarDay.today()
            do {
                try await data.write(.dailyTarget) { store in
                    try await store.fillCalculationWeight { profile, weight in
                        PrivateProfile(profile, targets: []).calculatedTarget(forKg: weight.kg, on: today)?.target.row
                    }
                }
            } catch {
                Self.logger.error("[Profile] fillCalculationWeight failed: \(String(describing: error), privacy: .public)")
            }
            return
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
}

nonisolated enum ProfileError: Error {
    case noTarget
}
