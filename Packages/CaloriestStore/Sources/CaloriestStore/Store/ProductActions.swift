import Foundation
import GRDB

public nonisolated struct NewProduct: Hashable, Sendable {

    public var name: String
    public var brand: String?
    public var source: FoodSource?
    public var catalogSlug: String?
    public var hasImage: Bool
    public var emoji: String?
    public var barcode: String?
    public var isLiquid: Bool
    public var per100: Nutrition
    public var servingG: Double?
    public var packageG: Double?

    public init(
        name: String,
        brand: String? = nil,
        source: FoodSource? = .userCreated,
        catalogSlug: String? = nil,
        hasImage: Bool = false,
        emoji: String? = nil,
        barcode: String? = nil,
        isLiquid: Bool = false,
        per100: Nutrition,
        servingG: Double? = nil,
        packageG: Double? = nil
    ) {
        self.name = name
        self.brand = brand?.trimmedNonEmpty
        self.source = source
        self.catalogSlug = catalogSlug?.trimmedNonEmpty
        self.hasImage = hasImage
        self.emoji = emoji?.trimmedNonEmpty
        self.barcode = Barcode.gtin14(barcode)
        self.isLiquid = isLiquid
        self.per100 = per100
        self.servingG = servingG
        self.packageG = packageG
    }

    func food(id: UUID, inLibrary: Bool, createdAt: Instant) -> Food {
        Food(
            id: id,
            inLibrary: inLibrary,
            name: name,
            brand: brand,
            source: source,
            catalogSlug: catalogSlug,
            hasImage: hasImage && catalogSlug != nil,
            emoji: emoji,
            barcode: barcode,
            isLiquid: isLiquid,
            kcalPer100: per100.kcal,
            proteinPer100: per100.macros?.protein,
            fatPer100: per100.macros?.fat,
            carbsPer100: per100.macros?.carbs,
            servingG: servingG,
            packageG: packageG,
            lastUsedInRecipeAt: nil,
            createdAt: createdAt
        )
    }
}

public nonisolated struct ProductEdit: Hashable, Sendable {

    public var name: String
    public var brand: String?
    public var isLiquid: Bool
    public var per100: Nutrition
    public var servingG: Double?

    public init(name: String, brand: String?, isLiquid: Bool, per100: Nutrition, servingG: Double?) {
        self.name = name
        self.brand = brand
        self.isLiquid = isLiquid
        self.per100 = per100
        self.servingG = servingG
    }
}

public nonisolated extension Store {

    @discardableResult
    func saveProduct(_ product: NewProduct) async throws -> UUID {
        try await perform(.product) { change in
            if let own = try LibraryLookup.product(barcode: product.barcode, slug: product.catalogSlug, in: change.db) {
                return own.id
            }
            let food = product.food(id: change.newID(), inLibrary: true, createdAt: change.now)
            try change.save(food)
            return food.id
        }
    }

    func renameProduct(_ id: UUID, name: String, brand: String?) async throws {
        try await perform(.product) { change in
            try change.rename(id, name: name, brand: brand)
        }
    }

    func setServing(of id: UUID, grams: Double?) async throws {
        try await perform(.product) { change in
            try change.setServing(of: id, grams: grams)
        }
    }

    func correctProduct(_ id: UUID, to edit: ProductEdit, updatesPastEntries: Bool) async throws {
        try await perform(.product) { change in
            var food = try change.existing(Food.self, id)
            food.name = edit.name
            food.brand = edit.brand?.trimmedNonEmpty
            food.isLiquid = edit.isLiquid
            food.per100 = edit.per100
            food.servingG = edit.servingG
            try change.save(food)
            guard updatesPastEntries else { return }
            let entries = try DiaryEntry.fetchAll(change.db, sql: "SELECT * FROM diaryEntries WHERE foodId = ?", arguments: [id])
            for var entry in entries {
                entry.nutrition = edit.per100.scaled(by: entry.grams / 100)
                try change.save(entry)
            }
        }
    }

    func removeProduct(_ id: UUID) async throws {
        try await perform(.product) { change in
            change.delete(Food.self, id)
        }
    }
}

nonisolated extension ChangeBuilder {

    mutating func rename(_ id: UUID, name: String, brand: String?) throws {
        var food = try existing(Food.self, id)
        food.name = name
        food.brand = brand?.trimmedNonEmpty
        try save(food)
    }

    mutating func setServing(of id: UUID, grams: Double?) throws {
        var food = try existing(Food.self, id)
        food.servingG = grams
        try save(food)
    }
}

nonisolated enum LibraryLookup {

    static func product(barcode: String?, slug: String?, in db: Database) throws -> Food? {
        try product(barcode: barcode, in: db) ?? product(slug: slug, in: db)
    }

    static func product(barcode: String?, in db: Database) throws -> Food? {
        guard let barcode = Barcode.gtin14(barcode) else { return nil }
        return try Food.fetchOne(db, sql: "SELECT * FROM foods WHERE inLibrary AND barcode = ?", arguments: [barcode])
    }

    static func product(slug: String?, in db: Database) throws -> Food? {
        guard let slug else { return nil }
        return try Food.fetchOne(db, sql: "SELECT * FROM foods WHERE inLibrary AND catalogSlug = ?", arguments: [slug])
    }
}
