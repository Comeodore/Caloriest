import Foundation
import GRDB

public nonisolated extension Store {

    func finishOnboarding(_ profile: Profile, weightKg: Double, target: DayTarget, today: CalendarDay) async throws {
        try await perform(.profile) { change in
            try change.save(profile)
            try change.save(Weight(day: today, kg: weightKg))
            try change.recordTarget(target, on: today)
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

    func recordTarget(_ target: DayTarget, on today: CalendarDay) async throws {
        try await perform(.dailyTarget) { change in
            try change.recordTarget(target, on: today)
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

    func clearManualTarget(calculated: DayTarget, today: CalendarDay) async throws {
        try await perform(.dailyTarget) { change in
            var profile = try change.existing(Profile.self, OnlyRow())
            profile.manualTarget = nil
            try change.save(profile)
            try change.recordTarget(calculated, on: today)
        }
    }

    func updatePlan(_ plan: Profile, clearsManualTarget: Bool, target: DayTarget, today: CalendarDay) async throws {
        try await perform(.plan) { change in
            var profile = plan
            profile.manualTarget = try clearsManualTarget ? nil : change.existing(Profile.self, OnlyRow()).manualTarget
            try change.save(profile)
            try change.recordTarget(target, on: today)
        }
    }
}

private nonisolated extension ChangeBuilder {

    mutating func recordTarget(_ target: DayTarget, on today: CalendarDay) throws {
        guard let known = try TargetLookup.target(on: today, in: db) else {
            try save(DailyTarget(firstDay: today.adding(days: -1), target: target))
            return
        }
        guard !known.isSame(as: target) else { return }
        try save(DailyTarget(firstDay: today, target: target))
    }
}

nonisolated enum TargetLookup {

    static func target(on day: CalendarDay, in db: Database) throws -> DayTarget? {
        try DailyTarget.fetchOne(db, sql: """
        SELECT * FROM dailyTargets WHERE firstDay <= ? ORDER BY firstDay DESC LIMIT 1
        """, arguments: [day])?.target
            ?? DailyTarget.fetchOne(db, sql: "SELECT * FROM dailyTargets ORDER BY firstDay LIMIT 1")?.target
    }
}
