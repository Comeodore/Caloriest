import Foundation
@testable import Caloriest

final nonisolated class MockFoodRepository: FoodRepositoryProtocol {

    var findByBarcodeHandler: ((String, String) async throws -> Food?)?
    private(set) var findByBarcodeCallCount = 0
    private(set) var findByBarcodeLastArgs: (barcode: String, uid: String)?

    var materializeAndLogError: Error?
    private(set) var materializeAndLogCallCount = 0
    private(set) var materializeAndLogLastFood: Food?
    private(set) var materializeAndLogLastDiaryEntry: DiaryEntry?
    private(set) var materializeAndLogLastUid: String?

    var applyIdentityEditHandler: ((String, String, String?, String) async throws -> Void)?
    private(set) var applyIdentityEditCallCount = 0
    private(set) var applyIdentityEditLastFoodIdPath: String?
    private(set) var applyIdentityEditLastName: String?
    private(set) var applyIdentityEditLastBrand: String?

    func findByBarcode(_ barcode: String, uid: String) async throws -> Food? {
        findByBarcodeCallCount += 1
        findByBarcodeLastArgs = (barcode, uid)
        if let handler = findByBarcodeHandler {
            return try await handler(barcode, uid)
        }
        return nil
    }

    @discardableResult
    func materializeAndLog(
        food: Food,
        diaryEntry: DiaryEntry,
        uid: String
    ) async throws -> (foodId: String, entryId: String) {
        materializeAndLogCallCount += 1
        materializeAndLogLastFood = food
        materializeAndLogLastDiaryEntry = diaryEntry
        materializeAndLogLastUid = uid
        if let materializeAndLogError {
            throw materializeAndLogError
        }
        return (foodId: "mock-food-id", entryId: "mock-entry-id")
    }

    func applyIdentityEdit(
        foodIdPath: String,
        name: String,
        brand: String?,
        uid: String
    ) async throws {
        applyIdentityEditCallCount += 1
        applyIdentityEditLastFoodIdPath = foodIdPath
        applyIdentityEditLastName = name
        applyIdentityEditLastBrand = brand
        if let handler = applyIdentityEditHandler {
            try await handler(foodIdPath, name, brand, uid)
        }
    }

    var fetchFoodHandler: ((String, String) async throws -> Food?)?
    private(set) var fetchFoodCallCount = 0
    private(set) var fetchFoodLastArgs: (foodIdPath: String, uid: String)?

    func fetchFood(foodIdPath: String, uid: String) async throws -> Food? {
        fetchFoodCallCount += 1
        fetchFoodLastArgs = (foodIdPath, uid)
        if let handler = fetchFoodHandler {
            return try await handler(foodIdPath, uid)
        }
        return nil
    }

    var updateDefaultServingHandler: ((String, Double?, String) async throws -> Void)?
    private(set) var updateDefaultServingCallCount = 0
    private(set) var updateDefaultServingLastFoodIdPath: String?
    private(set) var updateDefaultServingLastGrams: Double?
    private(set) var updateDefaultServingLastUid: String?

    func updateDefaultServing(foodIdPath: String, grams: Double?, uid: String) async throws {
        updateDefaultServingCallCount += 1
        updateDefaultServingLastFoodIdPath = foodIdPath
        updateDefaultServingLastGrams = grams
        updateDefaultServingLastUid = uid
        if let handler = updateDefaultServingHandler {
            try await handler(foodIdPath, grams, uid)
        }
    }

    var deleteFoodError: Error?
    private(set) var deleteFoodCallCount = 0
    private(set) var deleteFoodLastArgs: (foodId: String, uid: String)?

    func deleteFood(foodId: String, uid: String) async throws {
        deleteFoodCallCount += 1
        deleteFoodLastArgs = (foodId, uid)
        if let deleteFoodError {
            throw deleteFoodError
        }
    }

    var commitCartError: Error?
    var commitCartOutcome = CartCommitOutcome()
    private(set) var commitCartCallCount = 0
    private(set) var commitCartLastItems: [CartCommitItem]?
    private(set) var commitCartLastUid: String?

    @discardableResult
    func commitCart(items: [CartCommitItem], uid: String) async throws -> CartCommitOutcome {
        commitCartCallCount += 1
        commitCartLastItems = items
        commitCartLastUid = uid
        if let commitCartError {
            throw commitCartError
        }
        return commitCartOutcome
    }
}
