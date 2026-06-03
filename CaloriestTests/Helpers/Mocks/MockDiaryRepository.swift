import Foundation
@testable import Caloriest

final nonisolated class MockDiaryRepository: DiaryRepositoryProtocol {

    var addEntryHandler: ((DiaryEntry, String) async throws -> Void)?
    private(set) var addEntryCallCount = 0
    private(set) var addEntryLastEntry: DiaryEntry?
    private(set) var addEntryLastUid: String?

    var deleteEntryHandler: ((String, String) async throws -> Void)?
    private(set) var deleteEntryCallCount = 0
    private(set) var deleteEntryLastArgs: (id: String, uid: String)?

    func addEntry(_ entry: DiaryEntry, uid: String) async throws {
        addEntryCallCount += 1
        addEntryLastEntry = entry
        addEntryLastUid = uid
        if let handler = addEntryHandler {
            try await handler(entry, uid)
        }
    }

    func deleteEntry(id: String, uid: String) async throws {
        deleteEntryCallCount += 1
        deleteEntryLastArgs = (id, uid)
        if let handler = deleteEntryHandler {
            try await handler(id, uid)
        }
    }
}
