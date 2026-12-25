import Foundation
@testable import Caloriest

final nonisolated class MockFoodRepository: FoodRepositoryProtocol {

    var findByBarcodeHandler: ((String, String) async throws -> Food?)?
    private(set) var findByBarcodeCallCount = 0

    private(set) var applyIdentityEditCallCount = 0
    private(set) var applyIdentityEditLastFoodIdPath: String?
    private(set) var applyIdentityEditLastName: String?

    func findByBarcode(_ barcode: String, uid: String) async throws -> Food? {
        findByBarcodeCallCount += 1
        if let handler = findByBarcodeHandler {
            return try await handler(barcode, uid)
        }
        return nil
    }

    private(set) var saveCustomFoodCallCount = 0

    func saveCustomFood(_ food: Food, uid: String) async throws -> String {
        saveCustomFoodCallCount += 1
        return "mock-custom-food-id"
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
    }

    private(set) var updateProductCalls: [(foodIdPath: String, edit: ProductEdit, updatesPastEntries: Bool)] = []

    func updateProduct(foodIdPath: String, to edit: ProductEdit, updatesPastEntries: Bool, uid: String) async throws {
        updateProductCalls.append((foodIdPath, edit, updatesPastEntries))
    }

    var fetchFoodHandler: ((String, String) async throws -> Food?)?

    func fetchFood(foodIdPath: String, uid: String) async throws -> Food? {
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

    func deleteFood(foodId: String, uid: String) async throws {}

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
