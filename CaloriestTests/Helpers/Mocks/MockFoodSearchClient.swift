import Foundation
@testable import Caloriest

final nonisolated class MockFoodSearchClient: FoodSearchClientProtocol {

    var searchHandler: ((String, Int) async throws -> [FoodSearchHit])?
    private(set) var searchCallCount = 0
    private(set) var searchLastQuery: String?
    private(set) var searchLastPage: Int?

    var productHandler: ((String, String?, String?) async throws -> FoodProduct?)?
    private(set) var productCallCount = 0
    private(set) var productLastSlug: String?

    var barcodeHandler: ((String) async throws -> FoodProduct?)?
    private(set) var barcodeCallCount = 0
    private(set) var barcodeLastEAN: String?

    var aiLookupHandler: ((String) async throws -> FoodProduct?)?
    private(set) var aiLookupCallCount = 0
    private(set) var aiLookupLastQuery: String?

    func search(query: String, page: Int) async throws -> [FoodSearchHit] {
        searchCallCount += 1
        searchLastQuery = query
        searchLastPage = page
        if let handler = searchHandler {
            return try await handler(query, page)
        }
        return []
    }

    func product(slug: String, name: String?, brand: String?) async throws -> FoodProduct? {
        productCallCount += 1
        productLastSlug = slug
        if let handler = productHandler {
            return try await handler(slug, name, brand)
        }
        return nil
    }

    func barcode(_ ean: String) async throws -> FoodProduct? {
        barcodeCallCount += 1
        barcodeLastEAN = ean
        if let handler = barcodeHandler {
            return try await handler(ean)
        }
        return nil
    }

    func aiLookup(query: String) async throws -> FoodProduct? {
        aiLookupCallCount += 1
        aiLookupLastQuery = query
        if let handler = aiLookupHandler {
            return try await handler(query)
        }
        return nil
    }

    static func makeHit(
        id: String = "tk-1",
        slug: String = "mock-slug",
        name: String = "Mock Food",
        brand: String? = "Mock Brand",
        kcal100: Double? = 250,
        protein100: Double? = nil,
        fat100: Double? = nil,
        carbs100: Double? = nil,
        unit: String = "г",
        isLiquid: Bool = false,
        source: String? = nil,
        imageURL: String? = nil
    ) -> FoodSearchHit {
        FoodSearchHit(
            id: id,
            slug: slug,
            name: name,
            brand: brand,
            kcal100: kcal100,
            protein100: protein100,
            fat100: fat100,
            carbs100: carbs100,
            unit: unit,
            isLiquid: isLiquid,
            source: source,
            imageURL: imageURL
        )
    }

    static func makeProduct(
        found: Bool = true,
        cached: Bool = true,
        source: String = "zakaz",
        barcode: String? = nil,
        slug: String = "mock-slug",
        name: String = "Mock Food",
        brand: String? = "Mock Brand",
        isLiquid: Bool? = nil,
        unit: String? = nil,
        defaultServingG: Double? = nil,
        servingName: String? = nil,
        emoji: String? = nil,
        imageURL: String? = nil,
        kcal: Double = 250,
        protein: Double = 10,
        fat: Double = 8,
        carbs: Double = 35
    ) -> FoodProduct {
        FoodProduct(
            found: found,
            cached: cached,
            source: source,
            barcode: barcode,
            slug: slug,
            name: name,
            brand: brand,
            isLiquid: isLiquid,
            unit: unit,
            defaultServingG: defaultServingG,
            servingName: servingName,
            emoji: emoji,
            imageURL: imageURL,
            per100g: ProxyMacros(kcal: kcal, protein: protein, fat: fat, carbs: carbs)
        )
    }

    static func makeNotFoundProduct(slug: String = "missing-slug", barcode: String? = nil) -> FoodProduct {
        FoodProduct(
            found: false,
            cached: nil,
            source: nil,
            barcode: barcode,
            slug: slug,
            name: nil,
            brand: nil,
            isLiquid: nil,
            unit: nil,
            defaultServingG: nil,
            servingName: nil,
            emoji: nil,
            imageURL: nil,
            per100g: ProxyMacros(kcal: nil, protein: nil, fat: nil, carbs: nil)
        )
    }
}
