import Foundation
@testable import Caloriest

final nonisolated class MockDiaryRepository: DiaryRepositoryProtocol {

    var deleteEntryHandler: ((String, String) async throws -> Void)?
    private(set) var deleteEntryCallCount = 0
    private(set) var deleteEntryLastArgs: (id: String, uid: String)?

    var updateEntryHandler: ((String, Double, CachedMacros, String, String?, String) async throws -> Void)?
    private(set) var updateEntryCallCount = 0
    private(set) var updateEntryLastId: String?
    private(set) var updateEntryLastMeal: Meal?
    private(set) var updateEntryLastGrams: Double?
    private(set) var updateEntryLastMacros: CachedMacros?
    private(set) var updateEntryLastName: String?
    private(set) var updateEntryLastBrand: String?
    private(set) var updateEntryLastUid: String?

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
        name: String,
        brand: String?,
        uid: String
    ) async throws {
        updateEntryCallCount += 1
        updateEntryLastId = id
        updateEntryLastMeal = meal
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
