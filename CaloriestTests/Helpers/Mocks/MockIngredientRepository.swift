import Foundation
@testable import Caloriest

final nonisolated class MockIngredientRepository: IngredientRepositoryProtocol {

    var findByBarcodeHandler: ((String, String) async throws -> Ingredient?)?
    private(set) var findByBarcodeCallCount = 0
    private(set) var findByBarcodeLastBarcode: String?
    private(set) var findByBarcodeLastUid: String?

    func findByBarcode(_ barcode: String, uid: String) async throws -> Ingredient? {
        findByBarcodeCallCount += 1
        findByBarcodeLastBarcode = barcode
        findByBarcodeLastUid = uid
        if let handler = findByBarcodeHandler {
            return try await handler(barcode, uid)
        }
        return nil
    }

    var upsertHandler: ((Ingredient, [Ingredient], String) async throws -> Ingredient)?
    private(set) var upsertCallCount = 0
    private(set) var upsertLastIngredient: Ingredient?
    private(set) var upsertLastUid: String?

    @discardableResult
    func upsert(_ ingredient: Ingredient, matching existing: [Ingredient], uid: String) async throws -> Ingredient {
        upsertCallCount += 1
        upsertLastIngredient = ingredient
        upsertLastUid = uid
        if let handler = upsertHandler {
            return try await handler(ingredient, existing, uid)
        }
        return ingredient
    }
}
