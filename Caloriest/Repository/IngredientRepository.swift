import CaloriestStore
import Foundation

protocol IngredientRepositoryProtocol {
    func findByBarcode(_ barcode: String, uid: String) async throws -> Ingredient?
    @discardableResult
    func upsert(_ ingredient: Ingredient, matching existing: [Ingredient], uid: String) async throws -> Ingredient
}

struct IngredientRepository: IngredientRepositoryProtocol {
    let data: LocalData

    nonisolated init(data: LocalData = .shared) {
        self.data = data
    }

    @discardableResult
    func upsert(_ ingredient: Ingredient, matching existing: [Ingredient], uid: String) async throws -> Ingredient {
        let product = ingredient.newProduct
        let id = try await data.write(.recipe) { try await $0.rememberIngredient(product) }
        var saved = try await data.store.read(.product(id)).map(Ingredient.init) ?? ingredient
        saved.id = RowID.text(id)
        return saved
    }

    func findByBarcode(_ barcode: String, uid: String) async throws -> Ingredient? {
        try await data.store.read(.anyProduct(barcode: barcode)).map(Ingredient.init)
    }
}
