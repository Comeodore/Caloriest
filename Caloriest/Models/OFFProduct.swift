import Foundation

nonisolated struct OFFProductResponse: Codable {

    enum CodingKeys: String, CodingKey {
        case code
        case status
        case statusVerbose = "status_verbose"
        case product
    }

    let code: String?
    let status: Int
    let statusVerbose: String?
    let product: OFFProduct?
}

nonisolated struct OFFSearchResponse: Codable {

    enum CodingKeys: String, CodingKey {
        case count
        case page
        case pageSize = "page_size"
        case pageCount = "page_count"
        case products
        case skip
    }

    let count: Int?
    let page: Int?
    let pageSize: Int?
    let pageCount: Int?
    let products: [OFFProduct]
    let skip: Int?
}

nonisolated struct OFFProduct: Codable, Hashable {

    enum CodingKeys: String, CodingKey {
        case code
        case productName = "product_name"
        case productNameEn = "product_name_en"
        case brands
        case nutriments
        case servingSize = "serving_size"
        case servingQuantity = "serving_quantity"
        case imageSmallUrl = "image_small_url"
    }

    let code: String?
    let productName: String?
    let productNameEn: String?
    let brands: String?
    let nutriments: OFFNutriments?
    let servingSize: String?
    let servingQuantity: Double?
    let imageSmallUrl: String?

    func resolvedDisplayName() -> String {
        if let value = OFFProduct.firstNonEmpty(productNameEn) { return value }
        if let value = OFFProduct.firstNonEmpty(productName) { return value }
        if let value = OFFProduct.firstNonEmpty(brands) { return value }
        return "Untitled product"
    }

    func resolvedBrand() -> String? {
        OFFProduct.firstNonEmpty(brands)
    }

    private static func firstNonEmpty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    static func toSelectedFood(barcode: String, product: OFFProduct) -> SelectedFood? {
        guard let nutriments = product.nutriments else { return nil }
        guard let kcal = nutriments.energyKcal100g else { return nil }
        let macros = CachedMacros(
            kcal: kcal,
            p: nutriments.proteins100g ?? 0,
            f: nutriments.fat100g ?? 0,
            c: nutriments.carbohydrates100g ?? 0
        )
        return SelectedFood(
            name: product.resolvedDisplayName(),
            brand: product.resolvedBrand(),
            per100g: macros,
            defaultServingG: product.servingQuantity,
            provenance: .openFoodFacts(barcode: barcode, payload: product)
        )
    }
}

nonisolated struct OFFNutriments: Codable, Hashable {

    enum CodingKeys: String, CodingKey {
        case energyKcal100g = "energy-kcal_100g"
        case proteins100g = "proteins_100g"
        case fat100g = "fat_100g"
        case carbohydrates100g = "carbohydrates_100g"
    }

    let energyKcal100g: Double?
    let proteins100g: Double?
    let fat100g: Double?
    let carbohydrates100g: Double?
}
