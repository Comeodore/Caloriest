import Foundation

nonisolated struct RecipeShareEnvelope: Codable, Equatable {

    static let currentVersion = 1

    var v: Int
    var d: [RecipeShareDish]

    init(v: Int = RecipeShareEnvelope.currentVersion, d: [RecipeShareDish]) {
        self.v = v
        self.d = d
    }

    init(dishes: [Dish]) {
        self.v = RecipeShareEnvelope.currentVersion
        self.d = dishes.map(RecipeShareDish.init(from:))
    }
}

nonisolated struct RecipeShareDish: Codable, Equatable {

    enum CodingKeys: String, CodingKey {
        case name = "n"
        case imageURL = "i"
        case ingredients = "ing"
        case rawWeightG = "raw"
        case cookedWeightG = "ck"
        case totals = "t"
        case per100g = "p"
        case isLiquid = "l"
    }

    var name: String
    var imageURL: String?
    var ingredients: [RecipeShareIngredient]
    var rawWeightG: Double
    var cookedWeightG: Double?
    var totals: RecipeShareMacros
    var per100g: RecipeShareMacros
    var isLiquid: Bool?

    init(
        name: String,
        imageURL: String?,
        ingredients: [RecipeShareIngredient],
        rawWeightG: Double,
        cookedWeightG: Double?,
        totals: RecipeShareMacros,
        per100g: RecipeShareMacros,
        isLiquid: Bool?
    ) {
        self.name = name
        self.imageURL = imageURL
        self.ingredients = ingredients
        self.rawWeightG = rawWeightG
        self.cookedWeightG = cookedWeightG
        self.totals = totals
        self.per100g = per100g
        self.isLiquid = isLiquid
    }

    init(from dish: Dish) {
        self.name = dish.name
        self.imageURL = dish.imageURL
        self.ingredients = dish.ingredients.map(RecipeShareIngredient.init(from:))
        self.rawWeightG = dish.rawWeightG
        self.cookedWeightG = dish.cookedWeightG
        self.totals = RecipeShareMacros(dish.totals)
        self.per100g = RecipeShareMacros(dish.per100g)
        self.isLiquid = dish.isLiquid
    }
}

nonisolated struct RecipeShareIngredient: Codable, Equatable {

    enum CodingKeys: String, CodingKey {
        case name = "n"
        case brand = "b"
        case grams = "g"
        case per100g = "p"
        case isLiquid = "l"
        case imageURL = "i"
        case source = "s"
    }

    var name: String
    var brand: String?
    var grams: Double
    var per100g: RecipeShareMacros
    var isLiquid: Bool?
    var imageURL: String?
    var source: FoodSource?

    init(
        name: String,
        brand: String?,
        grams: Double,
        per100g: RecipeShareMacros,
        isLiquid: Bool?,
        imageURL: String?,
        source: FoodSource? = nil
    ) {
        self.name = name
        self.brand = brand
        self.grams = grams
        self.per100g = per100g
        self.isLiquid = isLiquid
        self.imageURL = imageURL
        self.source = source
    }

    init(from ingredient: DishIngredient) {
        self.name = ingredient.name
        self.brand = ingredient.brand
        self.grams = ingredient.grams
        self.per100g = RecipeShareMacros(ingredient.per100g)
        self.isLiquid = ingredient.isLiquid
        self.imageURL = ingredient.imageURL
        self.source = ingredient.source
    }
}

nonisolated struct RecipeShareMacros: Codable, Equatable {

    enum CodingKeys: String, CodingKey {
        case kcal = "k"
        case p
        case f
        case c
    }

    var kcal: Double
    var p: Double
    var f: Double
    var c: Double

    init(_ macros: CachedMacros) {
        self.kcal = macros.kcal
        self.p = macros.p
        self.f = macros.f
        self.c = macros.c
    }
}
