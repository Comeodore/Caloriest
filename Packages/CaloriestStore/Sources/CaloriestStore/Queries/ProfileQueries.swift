import Foundation
import GRDB

public nonisolated enum LaunchGate: Equatable, Sendable {
    case notDownloadedYet
    case needsOnboarding
    case diary
}

public nonisolated extension ScreenQuery {

    static func launchGate() -> Self where Value == LaunchGate {
        Self { db in
            if try Bool.fetchOne(db, sql: "SELECT EXISTS (SELECT 1 FROM profiles)") == true { return .diary }
            return try SyncState.current(in: db)?.knownRevision == nil ? .notDownloadedYet : .needsOnboarding
        }
    }

    static func profile() -> Self where Value == Profile? {
        Self { db in try LocalRows.find(OnlyRow(), in: db) }
    }

    static func lacksCalculationWeight() -> Self where Value == Bool {
        Self { db in
            guard let state = try SyncState.current(in: db), state.knownRevision != nil, !state.isOutdated,
                  let profile: Profile = try LocalRows.find(OnlyRow(), in: db) else { return false }
            let weight = try ScreenQuery<Weight?>.latestWeight().fetch(db)
            return profile.manualTarget == nil && profile.calculatedForKg == nil && weight != nil
        }
    }

    static func weights() -> Self where Value == [Weight] {
        Self { db in try Weight.fetchAll(db, sql: "SELECT * FROM weights ORDER BY day") }
    }

    static func latestWeight() -> Self where Value == Weight? {
        Self { db in try Weight.fetchOne(db, sql: "SELECT * FROM weights ORDER BY day DESC LIMIT 1") }
    }

    static func weight(on day: CalendarDay) -> Self where Value == Weight? {
        Self { db in try LocalRows.find(day, in: db) }
    }

    static func measurements() -> Self where Value == [Measurements] {
        Self { db in try Measurements.read(nil, in: db) }
    }

    static func unsentChanges() -> Self where Value == Int {
        Self { db in try PendingChange.count(in: db) }
    }
}
