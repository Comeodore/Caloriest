@preconcurrency import FirebaseFirestore
import Foundation
@testable import Caloriest

extension AppUser {

    static func makeMock(
        displayName: String? = "Mock User",
        profileComplete: Bool = true
    ) -> AppUser {
        AppUser(
            displayName: displayName,
            profileComplete: profileComplete
        )
    }
}

extension PrivateProfile {

    static func makeMock(
        sex: Sex = .male,
        dateOfBirth: Timestamp = Timestamp(date: Date(timeIntervalSince1970: 0)),
        heightCm: Double = 175,
        activity: ActivityLevel = .moderate,
        goal: Goal = .lose,
        targetKg: Double? = 75.0,
        deficitPct: Double? = -0.15,
        macroSplit: MacroSplit = .default
    ) -> PrivateProfile {
        PrivateProfile(
            id: nil,
            sex: sex,
            dateOfBirth: dateOfBirth,
            heightCm: heightCm,
            activity: activity,
            goal: goal,
            targetKg: targetKg,
            deficitPct: deficitPct,
            macroSplit: macroSplit,
            updatedAt: nil
        )
    }

    static func makeMockMaintain(
        sex: Sex = .female,
        dateOfBirth: Timestamp = Timestamp(date: Date(timeIntervalSince1970: 0)),
        heightCm: Double = 165,
        activity: ActivityLevel = .moderate
    ) -> PrivateProfile {
        PrivateProfile(
            id: nil,
            sex: sex,
            dateOfBirth: dateOfBirth,
            heightCm: heightCm,
            activity: activity,
            goal: .maintain,
            targetKg: nil,
            deficitPct: nil,
            macroSplit: .default,
            updatedAt: nil
        )
    }
}

extension DiaryEntry {

    static func makeMock(
        id: String? = nil,
        day: String = "2026-05-27",
        meal: Meal = .breakfast,
        foodId: String? = "mock-food-1",
        grams: Double = 100,
        cachedMacros: CachedMacros = CachedMacros(kcal: 100, p: 5, f: 2, c: 10),
        name: String? = nil,
        brand: String? = nil,
        isLiquid: Bool? = nil,
        emoji: String? = nil,
        imageURL: String? = nil
    ) -> DiaryEntry {
        DiaryEntry(
            id: id,
            day: day,
            meal: meal,
            foodId: foodId,
            dishId: nil,
            grams: grams,
            cachedMacros: cachedMacros,
            name: name,
            brand: brand,
            isLiquid: isLiquid,
            emoji: emoji,
            imageURL: imageURL,
            createdAt: nil,
            updatedAt: nil
        )
    }
}

extension Food {

    static func makeMock(
        id: String? = nil,
        name: String = "Mock Food",
        brand: String? = "Mock Brand",
        barcode: String? = nil,
        slug: String? = nil,
        per100g: CachedMacros = CachedMacros(kcal: 250, p: 10, f: 5, c: 40),
        defaultServingG: Double? = 100,
        source: FoodSource = .userCreated,
        isLiquid: Bool? = nil,
        emoji: String? = nil,
        imageURL: String? = nil
    ) -> Food {
        Food(
            id: id,
            name: name,
            brand: brand,
            barcode: barcode,
            slug: slug,
            per100g: per100g,
            defaultServingG: defaultServingG,
            source: source,
            isLiquid: isLiquid,
            emoji: emoji,
            imageURL: imageURL,
            createdAt: nil,
            updatedAt: nil
        )
    }
}

extension Ingredient {

    static func makeMock(
        id: String? = "mock-ingredient-1",
        name: String = "Mock Ingredient",
        brand: String? = nil,
        barcode: String? = nil,
        per100g: CachedMacros = CachedMacros(kcal: 100, p: 5, f: 2, c: 10),
        isLiquid: Bool? = nil,
        emoji: String? = nil,
        imageURL: String? = nil,
        source: FoodSource = .zakaz
    ) -> Ingredient {
        Ingredient(
            id: id,
            name: name,
            brand: brand,
            barcode: barcode,
            per100g: per100g,
            isLiquid: isLiquid,
            emoji: emoji,
            imageURL: imageURL,
            source: source,
            lastUsedAt: nil,
            createdAt: nil,
            updatedAt: nil
        )
    }
}

extension DishIngredient {

    static func makeMock(
        ingredientId: String? = "ingredients/mock-ingredient-1",
        name: String = "Mock Ingredient",
        brand: String? = nil,
        grams: Double = 100,
        per100g: CachedMacros = CachedMacros(kcal: 100, p: 5, f: 2, c: 10),
        isLiquid: Bool? = nil,
        emoji: String? = nil,
        imageURL: String? = nil,
        source: FoodSource? = .zakaz
    ) -> DishIngredient {
        DishIngredient(
            ingredientId: ingredientId,
            name: name,
            brand: brand,
            grams: grams,
            per100g: per100g,
            isLiquid: isLiquid,
            emoji: emoji,
            imageURL: imageURL,
            source: source
        )
    }
}

extension Dish {

    static func makeMock(
        id: String? = "mock-dish-1",
        name: String = "Mock Dish",
        descriptionText: String? = nil,
        emoji: String? = nil,
        imageURL: String? = nil,
        ingredients: [DishIngredient] = [DishIngredient.makeMock()],
        rawWeightG: Double = 100,
        cookedWeightG: Double? = nil,
        totals: CachedMacros = CachedMacros(kcal: 100, p: 5, f: 2, c: 10),
        per100g: CachedMacros = CachedMacros(kcal: 100, p: 5, f: 2, c: 10),
        isLiquid: Bool? = nil
    ) -> Dish {
        Dish(
            id: id,
            name: name,
            descriptionText: descriptionText,
            emoji: emoji,
            imageURL: imageURL,
            ingredients: ingredients,
            rawWeightG: rawWeightG,
            cookedWeightG: cookedWeightG,
            totals: totals,
            per100g: per100g,
            isLiquid: isLiquid,
            createdAt: nil,
            updatedAt: nil
        )
    }
}

extension WeightEntry {

    static func makeMock(
        kg: Double = 75.0
    ) -> WeightEntry {
        WeightEntry(
            id: nil,
            kg: kg,
            updatedAt: nil
        )
    }
}

extension SelectedFood {

    static func makeMockOwnLibrary(
        foodId: String = "mock-food-id",
        name: String = "Mock Library Food",
        brand: String? = "Mock Brand",
        per100g: CachedMacros = CachedMacros(kcal: 200, p: 8, f: 4, c: 30),
        defaultServingG: Double? = 100,
        lastLoggedGrams: Double? = nil,
        servingName: String? = nil,
        emoji: String? = nil,
        imageURL: String? = nil,
        isLiquid: Bool = false,
        source: FoodSource = .userCreated
    ) -> SelectedFood {
        SelectedFood(
            name: name,
            brand: brand,
            per100g: per100g,
            defaultServingG: defaultServingG,
            lastLoggedGrams: lastLoggedGrams,
            servingName: servingName,
            emoji: emoji,
            imageURL: imageURL,
            isLiquid: isLiquid,
            source: source,
            provenance: .ownLibrary(foodId: foodId)
        )
    }

    static func makeMockRemote(
        slug: String = "mock-slug",
        barcode: String? = "1234567890123",
        source: FoodSource = .zakaz,
        name: String = "Mock Remote Food",
        brand: String? = "Mock Brand",
        per100g: CachedMacros = CachedMacros(kcal: 350, p: 12, f: 8, c: 50),
        defaultServingG: Double? = 150,
        lastLoggedGrams: Double? = nil,
        servingName: String? = nil,
        emoji: String? = nil,
        imageURL: String? = nil,
        isLiquid: Bool = false
    ) -> SelectedFood {
        SelectedFood(
            name: name,
            brand: brand,
            per100g: per100g,
            defaultServingG: defaultServingG,
            lastLoggedGrams: lastLoggedGrams,
            servingName: servingName,
            emoji: emoji,
            imageURL: imageURL,
            isLiquid: isLiquid,
            source: source,
            provenance: .remote(slug: slug, barcode: barcode)
        )
    }
}

extension RemotePick {

    var value: Picked? {
        if case let .picked(value) = self { return value }
        return nil
    }
}
