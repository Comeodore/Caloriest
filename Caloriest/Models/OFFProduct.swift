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

    static var deviceLanguageCode: String? {
        Locale.current.language.languageCode?.identifier
    }

    static var localizedProductNameKey: String? {
        guard let lang = deviceLanguageCode else { return nil }
        return "product_name_\(lang)"
    }

    let code: String?
    let productName: String?
    let productNameEn: String?
    let productNameLocalized: String?
    let brands: String?
    let nutriments: OFFNutriments?
    let servingSize: String?
    let servingQuantity: Double?
    let imageSmallUrl: String?

    init(
        code: String?,
        productName: String?,
        productNameEn: String?,
        productNameLocalized: String?,
        brands: String?,
        nutriments: OFFNutriments?,
        servingSize: String?,
        servingQuantity: Double?,
        imageSmallUrl: String?
    ) {
        self.code = code
        self.productName = productName
        self.productNameEn = productNameEn
        self.productNameLocalized = productNameLocalized
        self.brands = brands
        self.nutriments = nutriments
        self.servingSize = servingSize
        self.servingQuantity = servingQuantity
        self.imageSmallUrl = imageSmallUrl
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        code = try container.decodeIfPresent(String.self, forKey: .code)
        productName = try container.decodeIfPresent(String.self, forKey: .productName)
        productNameEn = try container.decodeIfPresent(String.self, forKey: .productNameEn)
        brands = try container.decodeIfPresent(String.self, forKey: .brands)
        nutriments = try container.decodeIfPresent(OFFNutriments.self, forKey: .nutriments)
        servingSize = try container.decodeIfPresent(String.self, forKey: .servingSize)
        servingQuantity = try container.decodeIfPresent(Double.self, forKey: .servingQuantity)
        imageSmallUrl = try container.decodeIfPresent(String.self, forKey: .imageSmallUrl)

        productNameLocalized = try OFFProduct.decodeLocalizedName(from: decoder)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(code, forKey: .code)
        try container.encodeIfPresent(productName, forKey: .productName)
        try container.encodeIfPresent(productNameEn, forKey: .productNameEn)
        try container.encodeIfPresent(brands, forKey: .brands)
        try container.encodeIfPresent(nutriments, forKey: .nutriments)
        try container.encodeIfPresent(servingSize, forKey: .servingSize)
        try container.encodeIfPresent(servingQuantity, forKey: .servingQuantity)
        try container.encodeIfPresent(imageSmallUrl, forKey: .imageSmallUrl)
        try encodeLocalizedName(to: encoder)
    }

    private static func decodeLocalizedName(from decoder: Decoder) throws -> String? {
        guard let dynamicKey = localizedNameDynamicKey() else { return nil }
        let dynamicContainer = try decoder.container(keyedBy: DynamicCodingKey.self)
        return try dynamicContainer.decodeIfPresent(String.self, forKey: dynamicKey)
    }

    private func encodeLocalizedName(to encoder: Encoder) throws {
        guard let productNameLocalized, let dynamicKey = OFFProduct.localizedNameDynamicKey() else { return }
        var dynamicContainer = encoder.container(keyedBy: DynamicCodingKey.self)
        try dynamicContainer.encode(productNameLocalized, forKey: dynamicKey)
    }

    private static func localizedNameDynamicKey() -> DynamicCodingKey? {
        guard let localizedKey = localizedProductNameKey else { return nil }
        return DynamicCodingKey(stringValue: localizedKey)
    }

    func resolvedDisplayName() -> String {
        if let value = OFFProduct.firstNonEmpty(productNameLocalized) { return value }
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

nonisolated struct DynamicCodingKey: CodingKey {

    let stringValue: String
    let intValue: Int?

    init?(stringValue: String) {
        self.stringValue = stringValue
        intValue = nil
    }

    init?(intValue: Int) {
        stringValue = String(intValue)
        self.intValue = intValue
    }
}
