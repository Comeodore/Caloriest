import Foundation
import GRDB

public nonisolated struct ScreenQuery<Value: Equatable & Sendable>: Sendable {
    let fetch: @Sendable (Database) throws -> Value
}
