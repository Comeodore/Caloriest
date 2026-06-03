import Foundation
import OSLog

struct UITestFoodSearchClient: FoodSearchClientProtocol {

    private static let logger: Logger = .caloriest(.networkingFood)

    func search(query: String, page: Int = 0) async throws -> [FoodSearchHit] {
        Self.logger.info("[Food] UITestFoodSearchClient.search query.length=\(query.count, privacy: .public)")
        return UITestEnvironment.foodSearchHitFixture
    }

    func product(slug: String, name: String?, brand: String?) async throws -> FoodProduct? {
        Self.logger.info("[Food] UITestFoodSearchClient.product slug=\(slug, privacy: .public)")
        return UITestEnvironment.foodProductFixture(slug: slug, name: name, brand: brand)
    }

    func barcode(_ ean: String) async throws -> FoodProduct? {
        Self.logger.info("[Food] UITestFoodSearchClient.barcode ean=\(ean, privacy: .public)")
        return UITestEnvironment.foodProductFixture(barcode: ean)
    }
}
