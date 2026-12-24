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
    var emoji: String?
    var imageURL: String?
    var createdAt: Date?
    var updatedAt: Date?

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
        emoji: String?,
        imageURL: String?,
        createdAt: Date?,
        updatedAt: Date?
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
        self.emoji = emoji
        self.imageURL = imageURL
        self.createdAt = createdAt
        self.updatedAt = updatedAt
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

    var isShop: Bool {
        self == .zakaz || self == .silpo
    }

    init(from decoder: Decoder) throws {
        try self.init(wire: decoder.singleValueContainer().decode(String.self))
    }
}
