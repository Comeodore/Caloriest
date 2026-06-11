import Foundation
import OSLog

final nonisolated class UITestIngredientRepository: IngredientRepositoryProtocol {

    private static let logger: Logger = .caloriest(.repositoryIngredient)

    func findByBarcode(_ barcode: String, uid: String) async throws -> Ingredient? {
        Self.logger.info("[Ingredient] UITestIngredientRepository.findByBarcode barcode=\(barcode, privacy: .public)")
        return await MainActor.run {
            UITestIngredientStore.shared.find(barcode: barcode)
        }
    }

    @discardableResult
    func upsert(_ ingredient: Ingredient, matching existing: [Ingredient], uid: String) async throws -> Ingredient {
        Self.logger.info("[Ingredient] UITestIngredientRepository.upsert name=\(ingredient.name, privacy: .public)")
        return await MainActor.run {
            UITestIngredientStore.shared.upsert(ingredient)
        }
    }
}
