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

    var updateEntryHandler: ((String, Double, CachedMacros, String, String?, String) async throws -> Void)?
    private(set) var updateEntryCallCount = 0
    private(set) var updateEntryLastId: String?
    private(set) var updateEntryLastGrams: Double?
    private(set) var updateEntryLastMacros: CachedMacros?
    private(set) var updateEntryLastName: String?
    private(set) var updateEntryLastBrand: String?
    private(set) var updateEntryLastUid: String?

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

    func updateEntry(
        id: String,
        grams: Double,
        cachedMacros: CachedMacros,
        name: String,
        brand: String?,
        uid: String
    ) async throws {
        updateEntryCallCount += 1
        updateEntryLastId = id
        updateEntryLastGrams = grams
        updateEntryLastMacros = cachedMacros
        updateEntryLastName = name
        updateEntryLastBrand = brand
        updateEntryLastUid = uid
        if let handler = updateEntryHandler {
            try await handler(id, grams, cachedMacros, name, brand, uid)
        }
    }
}
