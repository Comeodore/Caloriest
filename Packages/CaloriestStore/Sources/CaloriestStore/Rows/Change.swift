import Foundation

public nonisolated struct Change: Codable, Equatable, Sendable {

    public var inserts: [SyncedTable: [WireObject]] = [:]
    public var updates: [SyncedTable: [WireObject]] = [:]
    public var deletes: [SyncedTable: [String]] = [:]

    public init() {}

    public var isEmpty: Bool {
        inserts.isEmpty && updates.isEmpty && deletes.isEmpty
    }
}

public nonisolated enum ChangeSubject: String, Codable, Sendable {
    case diary
    case product
    case recipe
    case weight
    case measurements
    case dailyTarget
    case plan
    case profile
}

public nonisolated enum StoreError: Error, Equatable {
    case missingRow(SyncedTable)
    case unreadableRow(SyncedTable)
    case brokenReference
    case receivedRecipe
}
