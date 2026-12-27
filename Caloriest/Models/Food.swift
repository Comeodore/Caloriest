import Foundation

nonisolated struct Food: Identifiable, Equatable {

    var id: String?
    var name: String
    var brand: String?
    var barcode: String?
    var slug: String?
    var per100g: CachedMacros
    var defaultServingG: Double?
    var packageG: Double?
    var source: FoodSource
    var isLiquid: Bool?
    var imageURL: String?

    init(
        id: String?,
        name: String,
        brand: String?,
        barcode: String?,
        slug: String? = nil,
        per100g: CachedMacros,
        defaultServingG: Double?,
        packageG: Double? = nil,
        source: FoodSource,
        isLiquid: Bool?,
        imageURL: String?
    ) {
        self.id = id
        self.name = name
        self.brand = brand
        self.barcode = barcode
        self.slug = slug
        self.per100g = per100g
        self.defaultServingG = defaultServingG
        self.packageG = packageG
        self.source = source
        self.isLiquid = isLiquid
        self.imageURL = imageURL
    }
}

nonisolated enum FoodSource: String, Codable, CaseIterable {
    case userCreated
    case zakaz
    case silpo
    case off
    case gemini

    init(wire raw: String?) {
        self = raw.flatMap(FoodSource.init(rawValue:)) ?? .zakaz
    }

    init(from decoder: Decoder) throws {
        try self.init(wire: decoder.singleValueContainer().decode(String.self))
    }
}
