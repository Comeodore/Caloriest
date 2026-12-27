import Foundation
import GRDB

public nonisolated struct Store: Sendable {

    let database: any DatabaseWriter
    let now: @Sendable () -> Date

    public init(directory: URL, now: @escaping @Sendable () -> Date = { Date() }) throws {
        try self.init(directory: directory, now: now, configuration: Configuration())
    }

    init(directory: URL, now: @escaping @Sendable () -> Date, configuration: Configuration) throws {
        var directory = directory
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try directory.setResourceValues(values)

        let pool = try DatabasePool(path: Self.file(in: directory).path, configuration: configuration)
        try Migrations.all.migrate(pool)
        database = pool
        self.now = now
    }

    public func close() throws {
        try database.close()
    }

    static func file(in directory: URL) -> URL {
        directory.appendingPathComponent("diary.sqlite")
    }
}

public nonisolated extension Store {

    func read<Value>(_ query: ScreenQuery<Value>) async throws -> Value {
        try await database.read(query.fetch)
    }

    func readNow<Value>(_ query: ScreenQuery<Value>) throws -> Value {
        try database.read(query.fetch)
    }

    func values<Value>(_ query: ScreenQuery<Value>) -> AsyncValueObservation<Value> {
        observation(query).values(in: database)
    }

    @MainActor
    func observe<Value>(
        _ query: ScreenQuery<Value>,
        onError: @escaping @MainActor (Error) -> Void,
        onChange: @escaping @MainActor (Value) -> Void
    ) -> AnyDatabaseCancellable {
        observation(query).start(in: database, scheduling: .immediate, onError: onError, onChange: onChange)
    }

    private func observation<Value>(_ query: ScreenQuery<Value>) -> ValueObservation<ValueReducers.RemoveDuplicates<ValueReducers.Fetch<Value>>> {
        ValueObservation.tracking(query.fetch).removeDuplicates()
    }
}
