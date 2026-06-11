import Foundation
import OSLog

struct UITestFoodSearchClient: FoodSearchClientProtocol {

    private static let logger: Logger = .caloriest(.networkingFood)

    func search(query: String, page: Int = 0) async throws -> [FoodSearchHit] {
        Self.logger.info("[Food] UITestFoodSearchClient.search query.length=\(query.count, privacy: .public)")
        let ingredientHits = UITestEnvironment.ingredientSearchHits(matching: query)
        if !ingredientHits.isEmpty {
            return ingredientHits
        }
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

    func aiLookup(query: String) async throws -> FoodProduct? {
        let state = UITestEnvironment.mockAIState ?? "loaded"
        Self.logger
            .info(
                "[Food] UITestFoodSearchClient.aiLookup query.length=\(query.count, privacy: .public) state=\(state, privacy: .public)"
            )
        if let delayMs = UITestEnvironment.mockAIDelayMs {
            Self.logger.info("[Food] UITestFoodSearchClient.aiLookup delaying \(delayMs, privacy: .public) ms")
            try await Task.sleep(for: .milliseconds(delayMs))
        }
        switch state {
        case "notfound":
            return nil
        case "ratelimited":
            throw FoodSearchError.rateLimited
        case "error":
            throw FoodSearchError.proxyUnavailable
        default:
            return UITestEnvironment.aiProductFixture(query: query)
        }
    }
}
