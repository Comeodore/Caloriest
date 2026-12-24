import SwiftUI

final nonisolated class PickRowActions {
    var toggleFood: @MainActor (Food) -> Void = { _ in }
    var editFood: @MainActor (Food) -> Void = { _ in }
    var deleteFood: @MainActor (String) -> Void = { _ in }
    var toggleRecipe: @MainActor (Dish) -> Void = { _ in }

    func unbind() {
        toggleFood = { _ in }
        editFood = { _ in }
        deleteFood = { _ in }
        toggleRecipe = { _ in }
    }
}

struct FoodPickRow: View, Equatable {

    let food: Food
    let picked: Bool
    let index: Int
    let count: Int
    let actions: PickRowActions

    nonisolated static func == (lhs: FoodPickRow, rhs: FoodPickRow) -> Bool {
        lhs.picked == rhs.picked && lhs.index == rhs.index && lhs.count == rhs.count && lhs.food == rhs.food
    }

    var body: some View {
        SelectRow(
            thumb: .food(imageURL: food.imageURL, emoji: food.emoji),
            name: food.name,
            brand: food.brand,
            serving: Quantity.amount(100, isLiquid: food.isLiquid),
            kcal: food.per100g.kcal,
            picked: picked,
            isEstimate: food.source == .gemini
        ) {
            actions.toggleFood(food)
        }
        .contextMenuLiftShape()
        .contextMenu {
            NutritionBasisMenuPicker(portionGrams: food.defaultServingG, isLiquid: food.isLiquid ?? false)
            EditProductMenuItem { actions.editFood(food) }
            if let foodId = food.id {
                DeleteProductMenuItem { actions.deleteFood(foodId) }
            }
        } preview: {
            FoodPreviewCard(food: food)
        }
        .hairlineBelow(index < count - 1)
        .glassSurfaceRow(index, of: count)
    }
}

struct RecipePickRow: View, Equatable {

    let dish: Dish
    let picked: Bool
    let index: Int
    let count: Int
    let actions: PickRowActions

    nonisolated static func == (lhs: RecipePickRow, rhs: RecipePickRow) -> Bool {
        lhs.picked == rhs.picked && lhs.index == rhs.index && lhs.count == rhs.count && lhs.dish == rhs.dish
    }

    var body: some View {
        SelectRow(
            thumb: .recipe(imageURL: dish.imageURL, emoji: dish.emoji),
            name: dish.name,
            brand: nil,
            serving: serving,
            kcal: kcal,
            picked: picked
        ) {
            actions.toggleRecipe(dish)
        }
        .hairlineBelow(index < count - 1)
        .glassSurfaceRow(index, of: count)
    }

    private var isFixed: Bool {
        RecipeMath.isFixed(cookedWeightG: dish.cookedWeightG)
    }

    private var serving: String {
        isFixed ? String(localized: "Whole recipe") : Quantity.amount(100, isLiquid: dish.isLiquid)
    }

    private var kcal: Double {
        isFixed ? dish.totals.kcal : dish.per100g.kcal
    }
}
