import Foundation
import GRDB

public nonisolated struct RecipeCard: Equatable, Identifiable, Sendable {

    public struct Line: Equatable, Identifiable, Sendable {

        public let ingredient: Recipe.Ingredient
        public let food: Food

        public var id: UUID {
            ingredient.id
        }
    }

    public let recipe: Recipe
    public let lines: [Line]
    public let totals: Nutrition
    public let per100: Nutrition
    public let rawWeightG: Double

    public var id: UUID {
        recipe.id
    }

    public init(_ recipe: Recipe, foods: [Food]) {
        self.init(recipe, foods: Dictionary(foods.map { ($0.id, $0) }) { $1 })
    }

    init(_ recipe: Recipe, foods: [UUID: Food]) {
        let lines = recipe.ingredients.compactMap { ingredient in
            foods[ingredient.foodId].map { Line(ingredient: ingredient, food: $0) }
        }
        let portions = lines.map { (grams: $0.ingredient.grams, per100: $0.food.per100) }
        self.recipe = recipe
        self.lines = lines
        totals = RecipeMath.totals(of: portions)
        rawWeightG = RecipeMath.rawWeight(of: portions)
        per100 = RecipeMath.per100(totals: totals, effectiveWeight: recipe.cookedWeightG ?? rawWeightG)
    }
}

nonisolated enum ReceivedRecipes {
    static let leavesOut = """
    id NOT IN (SELECT i.foodId FROM recipeIngredients i JOIN recipes r ON r.id = i.recipeId WHERE r.isReceived)
    """
}

public nonisolated extension ScreenQuery {

    static func hasReceivedRecipes() -> Self where Value == Bool {
        Self { db in
            try Bool.fetchOne(db, sql: "SELECT EXISTS (SELECT 1 FROM recipes WHERE isReceived AND inLibrary)") ?? false
        }
    }

    static func recipes() -> Self where Value == [RecipeCard] {
        Self { db in
            let foods = try foods(sql: "SELECT foodId FROM recipeIngredients", in: db)
            return try Recipe.read(nil, in: db)
                .filter(\.inLibrary)
                .sorted { ($0.name, $0.id.uuidString) < ($1.name, $1.id.uuidString) }
                .map { RecipeCard($0, foods: foods) }
        }
    }

    static func recipe(_ id: UUID) -> Self where Value == RecipeCard? {
        Self { db in
            guard let recipe: Recipe = try LocalRows.find(id, in: db) else { return nil }
            let foods = try foods(sql: "SELECT foodId FROM recipeIngredients WHERE recipeId = ?", arguments: [id], in: db)
            return RecipeCard(recipe, foods: foods)
        }
    }

    static func isPhotoInUse(_ photoId: String) -> Self where Value == Bool {
        Self { db in
            try Bool.fetchOne(db, sql: "SELECT EXISTS (SELECT 1 FROM recipes WHERE photoId = ?)", arguments: [photoId]) ?? false
        }
    }

    private static func foods(sql: String, arguments: StatementArguments = [], in db: Database) throws -> [UUID: Food] {
        let foods = try Food.fetchAll(db, sql: "SELECT * FROM foods WHERE id IN (\(sql))", arguments: arguments)
        return Dictionary(uniqueKeysWithValues: foods.map { ($0.id, $0) })
    }
}
