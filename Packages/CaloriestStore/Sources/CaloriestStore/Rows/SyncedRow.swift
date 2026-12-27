import Foundation
import GRDB

public nonisolated protocol RowKey: Hashable, Sendable, DatabaseValueConvertible {

    init?(wire: String)
    var wire: String { get }
}

nonisolated extension UUID: RowKey {

    public init?(wire: String) {
        self.init(uuidString: wire)
    }

    public var wire: String {
        uuidString.lowercased()
    }
}

nonisolated extension CalendarDay: RowKey {

    public init?(wire: String) {
        self.init(iso: wire)
    }

    public var wire: String {
        iso
    }
}

public nonisolated struct OnlyRow: RowKey {

    public init() {}

    public init?(wire _: String) {}

    public var wire: String {
        "1"
    }

    public var databaseValue: DatabaseValue {
        1.databaseValue
    }

    public static func fromDatabaseValue(_: DatabaseValue) -> OnlyRow? {
        OnlyRow()
    }
}

public nonisolated protocol SyncedRow: Codable, Equatable, Sendable, FetchableRecord, EncodableRecord {

    associatedtype Key: RowKey

    static var table: SyncedTable { get }
    static var keyColumn: String { get }
    static var fieldsSentTogether: [Set<String>] { get }
    static var isSentWhole: Bool { get }
    var key: Key { get }

    func rounded() -> Self

    static func read(_ key: Key?, in db: Database) throws -> [Self]
    func insert(in db: Database) throws
    func update(to new: Self, in db: Database) throws
    static func delete(_ key: Key, in db: Database) throws
}

public nonisolated extension SyncedRow {

    static var fieldsSentTogether: [Set<String>] {
        []
    }

    static var isSentWhole: Bool {
        false
    }
}

private nonisolated extension WireObject {

    static let idFields: Set<String> = ["id", "foodId", "recipeId"]

    func withLowercaseIDs() -> WireObject {
        var copy = self
        for (field, value) in self {
            switch value {
            case let .text(text) where Self.idFields.contains(field): copy[field] = .text(text.lowercased())
            case let .list(rows): copy[field] = .list(rows.map { $0.withLowercaseIDs() })
            default: break
            }
        }
        return copy
    }
}

nonisolated extension SyncedRow {

    init(wire object: WireObject) throws {
        self = try JSONDecoder().decode(Self.self, from: JSONEncoder().encode(object)).rounded()
    }

    func wire() throws -> WireObject {
        var object = try JSONDecoder().decode(WireObject.self, from: JSONEncoder().encode(self))
        for column in try databaseDictionary.keys where object[column] == nil {
            object[column] = .null
        }
        return object.withLowercaseIDs()
    }

    static func key(of object: WireObject) throws -> Key {
        guard let key = Key(wire: object[keyColumn]?.text ?? "") else { throw StoreError.unreadableRow(table) }
        return key
    }
}
