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

    @discardableResult
    func upsert(_ ingredient: Ingredient, matching existing: [Ingredient], uid: String) async throws -> Ingredient {
        ingredient
    }
}
