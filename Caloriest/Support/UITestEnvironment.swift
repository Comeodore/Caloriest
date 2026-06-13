import CaloriestShared
import Foundation
import os.log

enum UITestEnvironment {

    private static let logger: Logger = .caloriest(.appLifecycle)

    static var isRunningUITests: Bool {
        argument(.uiTesting)
    }

    static var shouldResetState: Bool {
        argument(.resetState)
    }

    static var shouldDisableAnimations: Bool {
        argument(.disableAnimations)
    }

    static var shouldSkipOnboarding: Bool {
        argument(.skipOnboarding)
    }

    static var isMockSignedIn: Bool {
        argument(.mockSignedIn)
    }

    static var isMockSignedOut: Bool {
        argument(.mockSignedOut)
    }

    static var shouldBypassFirebase: Bool {
        argument(.bypassFirebase)
    }

    static var shouldHoldLaunch: Bool {
        argument(.holdLaunch)
    }

    static var forcedLaunchStatic: Bool? {
        #if DEBUG
        if hasRawArgument(forceLaunchStaticArgument) {
            return true
        }
        if hasRawArgument(forceLaunchAnimatedArgument) {
            return false
        }
        return nil
        #else
        nil
        #endif
    }

    static var shouldSeedDiaryFixture: Bool {
        argument(.seedDiaryFixture)
    }

    static var shouldSeedDiaryFixtureLarge: Bool {
        argument(.seedDiaryFixtureLarge)
    }

    static var shouldSeedRecipesFixture: Bool {
        argument(.seedRecipesFixture)
    }

    static var shouldSeedIngredientHistoryFixture: Bool {
        argument(.seedIngredientHistoryFixture)
    }

    static var undoWindowMs: Duration {
        guard let raw = environment(.undoWindowMs), let ms = Int(raw), ms > 0 else {
            return .seconds(4)
        }
        return .milliseconds(ms)
    }

    static var coldDayDelayMs: Int {
        guard let raw = environment(.coldDayDelayMs), let ms = Int(raw), ms > 0 else {
            return 0
        }
        return ms
    }

    static var mockUsernameAvailable: Bool {
        argument(.mockUsernameAvailable)
    }

    static var shouldMockFoodSearchResults: Bool {
        argument(.mockFoodSearchResults)
    }

    static var mockAIState: String? {
        environment(.mockAIState)
    }

    static var mockAIDelayMs: Int? {
        guard let raw = environment(.mockAIDelayMs), let ms = Int(raw), ms > 0 else { return nil }
        return ms
    }

    static var foodSearchHitFixture: [FoodSearchHit] {
        [
            FoodSearchHit(
                id: "fixture-food-0",
                slug: "mock-apple",
                name: "Mock Apple",
                brand: "MockBrand",
                kcal100: 52,
                unit: "g",
                isLiquid: false,
                hasImage: false
            ),
            FoodSearchHit(
                id: "fixture-food-1",
                slug: "mock-banana",
                name: "Mock Banana",
                brand: "MockBrand",
                kcal100: 89,
                unit: "g",
                isLiquid: false,
                hasImage: false
            ),
            FoodSearchHit(
                id: "fixture-food-2",
                slug: "mock-chocolate-bar",
                name: "Mock Chocolate Bar",
                brand: "MockBrand",
                kcal100: 546,
                unit: "g",
                isLiquid: false,
                hasImage: false
            ),
            FoodSearchHit(
                id: "fixture-food-3",
                slug: "mock-milk",
                name: "Mock Milk",
                brand: "MockBrand",
                kcal100: 52,
                unit: "мл",
                isLiquid: true,
                hasImage: false
            )
        ]
    }

    static var ingredientSearchHitFixture: [FoodSearchHit] {
        [
            FoodSearchHit(
                id: "fixture-ing-hit-0",
                slug: "fixture-espresso",
                name: "Espresso",
                brand: nil,
                kcal100: 5,
                unit: "g",
                isLiquid: false,
                hasImage: false
            ),
            FoodSearchHit(
                id: "fixture-ing-hit-1",
                slug: "fixture-cream-20",
                name: "Cream 20%",
                brand: "MockDairy",
                kcal100: 207,
                unit: "g",
                isLiquid: false,
                hasImage: false
            ),
            FoodSearchHit(
                id: "fixture-ing-hit-2",
                slug: "fixture-vanilla-sugar",
                name: "Vanilla Sugar",
                brand: nil,
                kcal100: 400,
                unit: "g",
                isLiquid: false,
                hasImage: false
            )
        ]
    }

    static func ingredientSearchHits(matching query: String) -> [FoodSearchHit] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        return ingredientSearchHitFixture.filter { $0.name.localizedCaseInsensitiveContains(trimmed) }
    }

    static func ingredientHistoryFixture() -> [Ingredient] {
        [
            Ingredient(
                id: "fixture-ing-chicken",
                name: "Chicken Thigh Raw",
                brand: nil,
                barcode: "4820000000017",
                per100g: CachedMacros(kcal: 209, p: 17.2, f: 15.2, c: 0),
                isLiquid: false,
                emoji: "🍗",
                source: .tkProxy,
                lastUsedAt: nil,
                createdAt: nil,
                updatedAt: nil
            ),
            Ingredient(
                id: "fixture-ing-onion",
                name: "Yellow Onion",
                brand: nil,
                barcode: nil,
                per100g: CachedMacros(kcal: 40, p: 1.1, f: 0.1, c: 9.3),
                isLiquid: false,
                emoji: "🧅",
                source: .tkProxy,
                lastUsedAt: nil,
                createdAt: nil,
                updatedAt: nil
            ),
            Ingredient(
                id: "fixture-ing-sweet-potato",
                name: "Sweet Potato Raw",
                brand: nil,
                barcode: nil,
                per100g: CachedMacros(kcal: 86, p: 1.6, f: 0.1, c: 20.1),
                isLiquid: false,
                emoji: "🍠",
                source: .tkProxy,
                lastUsedAt: nil,
                createdAt: nil,
                updatedAt: nil
            ),
            Ingredient(
                id: "fixture-ing-olive-oil",
                name: "Olive Oil",
                brand: nil,
                barcode: nil,
                per100g: CachedMacros(kcal: 884, p: 0, f: 100, c: 0),
                isLiquid: false,
                emoji: "🫒",
                source: .tkProxy,
                lastUsedAt: nil,
                createdAt: nil,
                updatedAt: nil
            )
        ]
    }

    static func recipesFixture() -> [Dish] {
        [rafDishFixture(), sheetPanDishFixture()]
    }

    private static func rafDishFixture() -> Dish {
        Dish(
            id: "fixture-dish-raf",
            name: "Vanilla latte",
            emoji: "☕️",
            ingredients: [
                DishIngredient(
                    ingredientId: nil,
                    name: "Espresso",
                    brand: nil,
                    grams: 40,
                    per100g: CachedMacros(kcal: 5, p: 0.1, f: 0, c: 0.8),
                    isLiquid: false,
                    emoji: "☕️"
                ),
                DishIngredient(
                    ingredientId: nil,
                    name: "Cream 20%",
                    brand: "MockDairy",
                    grams: 100,
                    per100g: CachedMacros(kcal: 207, p: 2.8, f: 20, c: 3.7),
                    isLiquid: false,
                    emoji: nil
                ),
                DishIngredient(
                    ingredientId: nil,
                    name: "Vanilla Sugar",
                    brand: nil,
                    grams: 15,
                    per100g: CachedMacros(kcal: 400, p: 0, f: 0, c: 99.8),
                    isLiquid: false,
                    emoji: nil
                )
            ],
            rawWeightG: 155,
            cookedWeightG: nil,
            totals: CachedMacros(kcal: 269, p: 2.84, f: 20, c: 18.99),
            per100g: CachedMacros(kcal: 173.5483871, p: 1.8322581, f: 12.9032258, c: 12.2516129),
            isLiquid: true,
            createdAt: nil,
            updatedAt: nil
        )
    }

    private static func sheetPanDishFixture() -> Dish {
        Dish(
            id: "fixture-dish-sheetpan",
            name: "Sheet-Pan Garlic Chicken",
            emoji: "🍗",
            ingredients: [
                DishIngredient(
                    ingredientId: "ingredients/fixture-ing-chicken",
                    name: "Chicken Thigh Raw",
                    brand: nil,
                    grams: 800,
                    per100g: CachedMacros(kcal: 209, p: 17.2, f: 15.2, c: 0),
                    isLiquid: false,
                    emoji: "🍗"
                ),
                DishIngredient(
                    ingredientId: "ingredients/fixture-ing-onion",
                    name: "Yellow Onion",
                    brand: nil,
                    grams: 350,
                    per100g: CachedMacros(kcal: 40, p: 1.1, f: 0.1, c: 9.3),
                    isLiquid: false,
                    emoji: "🧅"
                ),
                DishIngredient(
                    ingredientId: "ingredients/fixture-ing-sweet-potato",
                    name: "Sweet Potato Raw",
                    brand: nil,
                    grams: 220,
                    per100g: CachedMacros(kcal: 86, p: 1.6, f: 0.1, c: 20.1),
                    isLiquid: false,
                    emoji: "🍠"
                ),
                DishIngredient(
                    ingredientId: "ingredients/fixture-ing-olive-oil",
                    name: "Olive Oil",
                    brand: nil,
                    grams: 30,
                    per100g: CachedMacros(kcal: 884, p: 0, f: 100, c: 0),
                    isLiquid: false,
                    emoji: "🫒"
                )
            ],
            rawWeightG: 1400,
            cookedWeightG: 1100,
            totals: CachedMacros(kcal: 2266.4, p: 144.97, f: 152.17, c: 76.77),
            per100g: CachedMacros(kcal: 206.0363636, p: 13.1790909, f: 13.8336364, c: 6.9790909),
            isLiquid: false,
            createdAt: nil,
            updatedAt: nil
        )
    }

    static func foodProductFixture(slug: String, name: String?, brand: String?) -> FoodProduct {
        let hit = (foodSearchHitFixture + ingredientSearchHitFixture).first { $0.slug == slug }
        return FoodProduct(
            found: true,
            cached: true,
            source: "tk",
            barcode: nil,
            slug: slug,
            name: name ?? hit?.name ?? "Mock Food",
            brand: brand ?? hit?.brand,
            isLiquid: hit?.isLiquid,
            unit: hit?.unit,
            defaultServingG: nil,
            servingName: nil,
            emoji: nil,
            per100g: ProxyMacros(
                kcal: hit?.kcal100 ?? 100,
                protein: 1,
                fat: 1,
                carbs: 20
            )
        )
    }

    static func foodProductFixture(barcode: String) -> FoodProduct {
        FoodProduct(
            found: true,
            cached: true,
            source: "tk",
            barcode: barcode,
            slug: "mock-scanned-product",
            name: "Mock Scanned Product",
            brand: "MockBrand",
            isLiquid: false,
            unit: "г",
            defaultServingG: nil,
            servingName: nil,
            emoji: nil,
            per100g: ProxyMacros(kcal: 250, protein: 8, fat: 12, carbs: 28)
        )
    }

    static func aiProductFixture(query: String) -> FoodProduct {
        FoodProduct(
            found: true,
            cached: false,
            source: "gemini",
            barcode: nil,
            slug: "gemini-mock-\(query.prefix(12))",
            name: "Mock AI \(query)",
            brand: "Gemini",
            isLiquid: false,
            unit: "g",
            defaultServingG: 278,
            servingName: "1 serving",
            emoji: "🍔",
            per100g: ProxyMacros(kcal: 225, protein: 9.7, fat: 14.4, carbs: 13.7)
        )
    }

    static var mockUid: String? {
        environment(.mockUid)
    }

    static var mockUsername: String? {
        environment(.mockUsername)
    }

    static var mockDisplayName: String? {
        environment(.mockDisplayName)
    }

    static var mockProfileComplete: Bool? {
        guard let raw = environment(.mockProfileCompleteRaw)?.lowercased() else { return nil }
        return raw == "true" || raw == "yes" || raw == "1"
    }

    static var fixedNow: Date? {
        guard let iso = environment(.fixedNowISO) else { return nil }
        return ISO8601DateFormatter().date(from: iso)
    }

    struct FixtureSpec {
        let id: String
        let meal: Meal
        let name: String
        let macros: CachedMacros
        var brand: String?
        var grams: Double = 100
    }

    static func diaryFixture(day: String) -> [DiaryEntry] {
        let specs: [FixtureSpec] = [
            FixtureSpec(
                id: "fixture-b1", meal: .breakfast, name: "Mock Oats",
                macros: CachedMacros(kcal: 290, p: 10, f: 5, c: 52), brand: "MockBrand", grams: 80
            ),
            FixtureSpec(id: "fixture-b2", meal: .breakfast, name: "Mock Eggs", macros: CachedMacros(kcal: 155, p: 13, f: 11, c: 1)),
            FixtureSpec(id: "fixture-b3", meal: .breakfast, name: "Mock Yoghurt", macros: CachedMacros(kcal: 120, p: 8, f: 5, c: 12)),
            FixtureSpec(id: "fixture-l1", meal: .lunch, name: "Mock Chicken", macros: CachedMacros(kcal: 250, p: 20, f: 8, c: 25)),
            FixtureSpec(id: "fixture-l2", meal: .lunch, name: "Mock Rice", macros: CachedMacros(kcal: 180, p: 4, f: 1, c: 40)),
            FixtureSpec(id: "fixture-d1", meal: .dinner, name: "Mock Salmon", macros: CachedMacros(kcal: 320, p: 25, f: 12, c: 28))
        ]
        return specs.map { DiaryEntry(spec: $0, day: day) }
    }

    static func diaryFixtureLarge(day: String) -> [DiaryEntry] {
        let specs: [FixtureSpec] = [
            FixtureSpec(id: "fix-b0", meal: .breakfast, name: "Mock Oats", macros: CachedMacros(kcal: 290, p: 10, f: 5, c: 52)),
            FixtureSpec(id: "fix-b1", meal: .breakfast, name: "Mock Eggs", macros: CachedMacros(kcal: 155, p: 13, f: 11, c: 1)),
            FixtureSpec(id: "fix-b2", meal: .breakfast, name: "Mock Yoghurt", macros: CachedMacros(kcal: 120, p: 8, f: 5, c: 12)),
            FixtureSpec(id: "fix-b3", meal: .breakfast, name: "Mock Toast", macros: CachedMacros(kcal: 95, p: 3, f: 1, c: 18)),
            FixtureSpec(id: "fix-b4", meal: .breakfast, name: "Mock Banana", macros: CachedMacros(kcal: 89, p: 1, f: 0, c: 23)),
            FixtureSpec(id: "fix-l0", meal: .lunch, name: "Mock Chicken", macros: CachedMacros(kcal: 250, p: 20, f: 8, c: 25)),
            FixtureSpec(id: "fix-l1", meal: .lunch, name: "Mock Rice", macros: CachedMacros(kcal: 180, p: 4, f: 1, c: 40)),
            FixtureSpec(id: "fix-l2", meal: .lunch, name: "Mock Salad", macros: CachedMacros(kcal: 75, p: 3, f: 4, c: 8)),
            FixtureSpec(id: "fix-l3", meal: .lunch, name: "Mock Bread", macros: CachedMacros(kcal: 110, p: 4, f: 1, c: 22)),
            FixtureSpec(id: "fix-l4", meal: .lunch, name: "Mock Soup", macros: CachedMacros(kcal: 140, p: 7, f: 5, c: 18)),
            FixtureSpec(id: "fix-d0", meal: .dinner, name: "Mock Salmon", macros: CachedMacros(kcal: 320, p: 25, f: 12, c: 28)),
            FixtureSpec(id: "fix-d1", meal: .dinner, name: "Mock Pasta", macros: CachedMacros(kcal: 370, p: 14, f: 6, c: 65)),
            FixtureSpec(id: "fix-d2", meal: .dinner, name: "Mock Broccoli", macros: CachedMacros(kcal: 55, p: 4, f: 1, c: 10)),
            FixtureSpec(id: "fix-d3", meal: .dinner, name: "Mock Steak", macros: CachedMacros(kcal: 271, p: 26, f: 17, c: 0)),
            FixtureSpec(id: "fix-d4", meal: .dinner, name: "Mock Potato", macros: CachedMacros(kcal: 130, p: 3, f: 0, c: 30)),
            FixtureSpec(id: "fix-o0", meal: .other, name: "Mock Apple", macros: CachedMacros(kcal: 52, p: 0, f: 0, c: 14)),
            FixtureSpec(id: "fix-o1", meal: .other, name: "Mock Protein Bar", macros: CachedMacros(kcal: 210, p: 20, f: 7, c: 18)),
            FixtureSpec(id: "fix-o2", meal: .other, name: "Mock Almonds", macros: CachedMacros(kcal: 170, p: 6, f: 15, c: 6)),
            FixtureSpec(id: "fix-o3", meal: .other, name: "Mock Greek Yoghurt", macros: CachedMacros(kcal: 100, p: 10, f: 3, c: 8)),
            FixtureSpec(id: "fix-o4", meal: .other, name: "Mock Coffee", macros: CachedMacros(kcal: 5, p: 0, f: 0, c: 1))
        ]
        return specs.map { DiaryEntry(spec: $0, day: day) }
    }

    static func logSnapshot() {
        guard isRunningUITests else { return }
        let args = ProcessInfo.processInfo.arguments
            .filter { $0.hasPrefix("--") }
            .joined(separator: " ")
        logger.info("UITest snapshot — args: \(args, privacy: .public)")
    }

    private static let forceLaunchStaticArgument = "-ForceLaunchStatic"
    private static let forceLaunchAnimatedArgument = "-ForceLaunchAnimated"

    private static func argument(_ key: UITestLaunchArgument) -> Bool {
        ProcessInfo.processInfo.arguments.contains(key.rawValue)
    }

    private static func hasRawArgument(_ name: String) -> Bool {
        ProcessInfo.processInfo.arguments.contains(name)
    }

    private static func environment(_ key: UITestLaunchEnvironment) -> String? {
        let raw = ProcessInfo.processInfo.environment[key.rawValue]
        guard let raw, !raw.isEmpty else { return nil }
        return raw
    }
}

extension DiaryEntry {

    init(spec: UITestEnvironment.FixtureSpec, day: String) {
        self.init(
            id: spec.id,
            day: day,
            meal: spec.meal,
            foodId: nil,
            dishId: nil,
            grams: spec.grams,
            cachedMacros: spec.macros,
            name: spec.name,
            brand: spec.brand,
            isLiquid: nil,
            createdAt: nil,
            updatedAt: nil
        )
    }
}
