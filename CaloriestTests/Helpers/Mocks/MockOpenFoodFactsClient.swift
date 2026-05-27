import Foundation
@testable import Caloriest

final nonisolated class MockOpenFoodFactsClient: OpenFoodFactsClientProtocol {

    var searchHandler: ((String, Int) async throws -> OFFSearchResponse)?
    private(set) var searchCallCount = 0
    private(set) var searchLastQuery: String?
    private(set) var searchLastPageSize: Int?

    func search(query: String, pageSize: Int) async throws -> OFFSearchResponse {
        searchCallCount += 1
        searchLastQuery = query
        searchLastPageSize = pageSize
        if let handler = searchHandler {
            return try await handler(query, pageSize)
        }
        return try MockOpenFoodFactsClient.emptyResponse()
    }

    static func emptyResponse() throws -> OFFSearchResponse {
        let json = Data("""
        {"count":0,"page":1,"page_size":20,"page_count":0,"products":[],"skip":0}
        """.utf8)
        return try JSONDecoder().decode(OFFSearchResponse.self, from: json)
    }

    static func responseWithProducts(_ products: [OFFProduct]) throws -> OFFSearchResponse {
        let encodedProducts: [String] = products.map { product in
            let name = product.productName ?? ""
            let nameEn = product.productNameEn ?? ""
            let brands = product.brands ?? ""
            let code = product.code ?? ""
            let kcal = product.nutriments?.energyKcal100g ?? 0
            let p = product.nutriments?.proteins100g ?? 0
            let f = product.nutriments?.fat100g ?? 0
            let c = product.nutriments?.carbohydrates100g ?? 0
            return """
            {"code":"\(code)","product_name":"\(name)","product_name_en":"\(nameEn)","brands":"\(brands)","nutriments":{"energy-kcal_100g":\(
                kcal
            ),"proteins_100g":\(p),"fat_100g":\(f),"carbohydrates_100g":\(c)}}
            """
        }
        let productsJson = encodedProducts.joined(separator: ",")
        let json = Data("""
        {"count":\(products.count),"page":1,"page_size":20,"page_count":1,"products":[\(productsJson)],"skip":0}
        """.utf8)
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
        let json = Data("""
        {"code":"\(code)","product_name":"\(name)","product_name_en":"\(name)","brands":"Mock Brand","nutriments":{"energy-kcal_100g":\(
            kcal
        ),"proteins_100g":\(p),"fat_100g":\(f),"carbohydrates_100g":\(c)}}
        """.utf8)
        return try JSONDecoder().decode(OFFProduct.self, from: json)
    }
}
