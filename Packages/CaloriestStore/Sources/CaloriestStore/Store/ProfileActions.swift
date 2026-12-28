import Foundation
import GRDB

public nonisolated extension Store {

    func finishOnboarding(_ profile: Profile, weightKg: Double, target: DayTarget, today: CalendarDay) async throws {
        try await perform(.profile) { change in
            try change.save(profile, with: CalculatedTarget(target: target, forKg: weightKg), on: today)
            try change.save(Weight(day: today, kg: weightKg))
        }
    }

    func saveWeight(_ kg: Double, on day: CalendarDay) async throws {
        try await perform(.weight) { change in
            try change.save(Weight(day: day, kg: kg))
        }
    }

    func saveMeasurements(_ measurements: Measurements) async throws {
        try await perform(.measurements) { change in
            if measurements.values.isEmpty {
                change.delete(Measurements.self, measurements.day)
            } else {
                try change.save(measurements)
            }
        }
    }

    func deleteMeasurements(_ measurements: Measurements) async throws {
        try await perform(.measurements) { change in
            guard try LocalRows.find(measurements.day, in: change.db) == measurements.rounded() else { return }
            change.delete(Measurements.self, measurements.day)
        }
    }

    func setManualTarget(_ target: DayTarget, today: CalendarDay) async throws {
        try await perform(.dailyTarget) { change in
            var profile = try change.existing(Profile.self, OnlyRow())
            profile.manualTarget = target
            try change.save(profile)
            try change.recordTarget(target, on: today)
        }
    }

    func setCalculatedTarget(_ calculated: CalculatedTarget, today: CalendarDay) async throws {
        try await perform(.dailyTarget) { change in
            try change.save(change.existing(Profile.self, OnlyRow()), with: calculated, on: today)
        }
    }

    func fillCalculationWeight(calculate: @escaping @Sendable (Profile, Weight) -> DayTarget?) async throws {
        try await perform(.dailyTarget) { change in
            guard try ScreenQuery.lacksCalculationWeight().fetch(change.db) else { return }
            var profile = try change.existing(Profile.self, OnlyRow())
            let inForce = try TargetLookup.latest(in: change.db)?.target
            let weights = try ScreenQuery.weights().fetch(change.db)
            let ofTheTarget = weights.last { weight in
                guard let inForce, let calculated = calculate(profile, weight) else { return false }
                return calculated.isSame(as: inForce)
            }
            profile.calculatedForKg = (ofTheTarget ?? weights.last)?.kg
            try change.save(profile)
        }
    }

    func updatePlan(_ plan: Profile, calculated: CalculatedTarget?, today: CalendarDay) async throws {
        try await perform(.plan) { change in
            if let calculated {
                try change.save(plan, with: calculated, on: today)
                return
            }
            let old = try change.existing(Profile.self, OnlyRow())
            var profile = plan
            profile.manualTarget = old.manualTarget
            profile.calculatedForKg = old.calculatedForKg
            try change.save(profile)
        }
    }
}

private nonisolated extension ChangeBuilder {

    mutating func save(_ profile: Profile, with calculated: CalculatedTarget, on today: CalendarDay) throws {
        var profile = profile
        profile.manualTarget = nil
        profile.calculatedForKg = calculated.forKg
        try save(profile)
        try recordTarget(calculated.target, on: today)
    }

    mutating func recordTarget(_ target: DayTarget, on today: CalendarDay) throws {
        guard let latest = try TargetLookup.latest(in: db) else {
            try save(DailyTarget(firstDay: today.adding(days: -1), target: target))
            return
        }
        guard !latest.target.isSame(as: target) else { return }
        // After a flight west, or with the clock set back, the latest row is of a day that has not come here yet.
        try save(DailyTarget(firstDay: max(today, latest.firstDay), target: target))
    }
}

nonisolated enum TargetLookup {

    static func latest(in db: Database) throws -> DailyTarget? {
        try DailyTarget.fetchOne(db, sql: "SELECT * FROM dailyTargets ORDER BY firstDay DESC LIMIT 1")
    }
}
