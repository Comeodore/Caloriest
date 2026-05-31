import Foundation
@testable import Caloriest

final nonisolated class MockOpenFoodFactsClient: OpenFoodFactsClientProtocol {

    var searchHandler: ((String, Int) async throws -> OFFSearchResponse)?
    private(set) var searchCallCount = 0
    private(set) var searchLastQuery: String?
    private(set) var searchLastPageSize: Int?

    var productHandler: ((String) async throws -> OFFProductResponse)?
    private(set) var productCallCount = 0
    private(set) var productLastBarcode: String?

    func search(query: String, pageSize: Int) async throws -> OFFSearchResponse {
        searchCallCount += 1
        searchLastQuery = query
        searchLastPageSize = pageSize
        if let handler = searchHandler {
            return try await handler(query, pageSize)
        }
        return try MockOpenFoodFactsClient.emptyResponse()
    }

    func product(barcode: String) async throws -> OFFProductResponse {
        productCallCount += 1
        productLastBarcode = barcode
        if let handler = productHandler {
            return try await handler(barcode)
        }
        return try MockOpenFoodFactsClient.notFoundResponse(barcode: barcode)
    }

    static func notFoundResponse(barcode: String) throws -> OFFProductResponse {
        try JSONDecoder().decode(OFFProductResponse.self, from: OFFJSONFixtures.notFound(barcode: barcode))
    }

    static func productResponse(_ product: OFFProduct, code: String) throws -> OFFProductResponse {
        let name = product.productName ?? ""
        let kcal = product.nutriments?.energyKcal100g ?? 0
        let p = product.nutriments?.proteins100g ?? 0
        let f = product.nutriments?.fat100g ?? 0
        let c = product.nutriments?.carbohydrates100g ?? 0
        let json = OFFJSONFixtures.productResponse(barcode: code, name: name, kcal: kcal, p: p, f: f, c: c)
        return try JSONDecoder().decode(OFFProductResponse.self, from: json)
    }

    static func emptyResponse() throws -> OFFSearchResponse {
        try JSONDecoder().decode(OFFSearchResponse.self, from: OFFJSONFixtures.emptySearchResponse())
    }

    static func responseWithProducts(_ products: [OFFProduct]) throws -> OFFSearchResponse {
        let searchProducts = products.map { product in
            OFFJSONFixtures.SearchProduct(
                barcode: product.code ?? "",
                name: product.productName ?? "",
                kcal: product.nutriments?.energyKcal100g ?? 0,
                p: product.nutriments?.proteins100g ?? 0,
                f: product.nutriments?.fat100g ?? 0,
                c: product.nutriments?.carbohydrates100g ?? 0
            )
        }
        let json = OFFJSONFixtures.searchResponse(products: searchProducts)
        return try JSONDecoder().decode(OFFSearchResponse.self, from: json)
    }

    static func makeProduct(
        code: String = "1234567890123",
        name: String = "Mock Product",
        kcal: Double = 200,
        p: Double = 10,
        f: Double = 5,
        c: Double = 30
    ) throws -> OFFProduct {
        let json = OFFJSONFixtures.productResponse(barcode: code, name: name, kcal: kcal, p: p, f: f, c: c)
        let response = try JSONDecoder().decode(OFFProductResponse.self, from: json)
        guard let product = response.product else {
            throw MockOpenFoodFactsClientError.noProduct
        }
        return product
    }

    private enum MockOpenFoodFactsClientError: Error {
        case noProduct
    }
}
