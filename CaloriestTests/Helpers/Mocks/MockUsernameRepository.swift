import Foundation
@testable import Caloriest

final nonisolated class MockUsernameRepository: UsernameRepositoryProtocol {

    var isTakenHandler: ((String) async throws -> Bool)?
    private(set) var isTakenCallCount = 0
    private(set) var isTakenLastArg: String?

    func isTaken(_ username: String) async throws -> Bool {
        isTakenCallCount += 1
        isTakenLastArg = username
        if let handler = isTakenHandler {
            return try await handler(username)
        }
        return false
    }
}
