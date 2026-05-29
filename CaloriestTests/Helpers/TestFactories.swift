import CaloriestShared
@preconcurrency import FirebaseFirestore
import Foundation
@testable import Caloriest

extension AppUser {

    static func makeMock(
        username: String = "mock_user",
        displayName: String? = "Mock User",
        profileComplete: Bool = true,
        shareLibrary: Bool = false
    ) -> AppUser {
        AppUser(
            username: username,
            displayName: displayName,
            shareLibrary: shareLibrary,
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
        pacePerWeekKg: Double? = 0.21,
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
            pacePerWeekKg: pacePerWeekKg,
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
            pacePerWeekKg: nil,
            targetKg: nil,
            deficitPct: nil,
            macroSplit: .default,
            updatedAt: nil
        )
    }
}

extension DiaryEntry {

    static func makeMock(
        day: String = "2026-05-27",
        meal: Meal = .breakfast,
        foodId: String? = "mock-food-1",
        grams: Double = 100,
        cachedMacros: CachedMacros = CachedMacros(kcal: 100, p: 5, f: 2, c: 10),
        name: String? = nil
    ) -> DiaryEntry {
        DiaryEntry(
            id: nil,
            day: day,
            meal: meal,
            foodId: foodId,
            dishId: nil,
            grams: grams,
            cachedMacros: cachedMacros,
            name: name,
            createdAt: nil,
            updatedAt: nil
        )
    }
}

extension Food {

    static func makeMock(
        name: String = "Mock Food",
        brand: String? = "Mock Brand",
        barcode: String? = nil,
        per100g: CachedMacros = CachedMacros(kcal: 250, p: 10, f: 5, c: 40),
        defaultServingG: Double? = 100,
        source: FoodSource = .userCreated,
        isFavorite: Bool? = nil
    ) -> Food {
        Food(
            id: nil,
            name: name,
            brand: brand,
            barcode: barcode,
            per100g: per100g,
            defaultServingG: defaultServingG,
            source: source,
            isFavorite: isFavorite,
            createdAt: nil,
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
        defaultServingG: Double? = 100
    ) -> SelectedFood {
        SelectedFood(
            name: name,
            brand: brand,
            per100g: per100g,
            defaultServingG: defaultServingG,
            provenance: .ownLibrary(foodId: foodId)
        )
    }

    static func makeMockOFF(
        barcode: String = "1234567890123",
        name: String = "Mock OFF Food",
        brand: String? = "Mock OFF Brand",
        per100g: CachedMacros = CachedMacros(kcal: 350, p: 12, f: 8, c: 50),
        defaultServingG: Double? = 150
    ) -> SelectedFood {
        let offProduct = OFFProduct(
            code: barcode,
            productName: name,
            productNameEn: name,
            productNameLocalized: nil,
            brands: brand,
            nutriments: OFFNutriments(
                energyKcal100g: per100g.kcal,
                proteins100g: per100g.p,
                fat100g: per100g.f,
                carbohydrates100g: per100g.c
            ),
            servingSize: nil,
            servingQuantity: defaultServingG,
            imageSmallUrl: nil
        )
        return SelectedFood(
            name: name,
            brand: brand,
            per100g: per100g,
            defaultServingG: defaultServingG,
            provenance: .openFoodFacts(barcode: barcode, payload: offProduct)
        )
    }
}
