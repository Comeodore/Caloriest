import Foundation
@testable import Caloriest

final nonisolated class MockDiaryRepository: DiaryRepositoryProtocol {

    var deleteEntryHandler: ((String, String) async throws -> Void)?
    private(set) var deleteEntryCallCount = 0
    private(set) var deleteEntryLastArgs: (id: String, uid: String)?

    var updateEntryHandler: (() async throws -> Void)?
    private(set) var updateEntryLastGrams: Double?
    private(set) var updateEntryLastMacros: CachedMacros?

    func deleteEntry(id: String, uid: String) async throws {
        deleteEntryCallCount += 1
        deleteEntryLastArgs = (id, uid)
        if let handler = deleteEntryHandler {
            try await handler(id, uid)
        }
    }

    func updateEntry(
        id: String,
        meal: Meal,
        grams: Double,
        cachedMacros: CachedMacros,
        newName: NewName?,
        uid: String
    ) async throws {
        updateEntryLastGrams = grams
        updateEntryLastMacros = cachedMacros
        try await updateEntryHandler?()
    }
}
