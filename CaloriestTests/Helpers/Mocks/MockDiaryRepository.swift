import Foundation
@testable import Caloriest

final nonisolated class MockDiaryRepository: DiaryRepositoryProtocol {

    var deleteEntryHandler: ((String, String) async throws -> Void)?
    private(set) var deleteEntryCallCount = 0
    private(set) var deleteEntryLastArgs: (id: String, uid: String)?

    func deleteEntry(id: String, uid: String) async throws {
        deleteEntryCallCount += 1
        deleteEntryLastArgs = (id, uid)
        if let handler = deleteEntryHandler {
            try await handler(id, uid)
        }
    }
}
