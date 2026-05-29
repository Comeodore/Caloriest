import CaloriestShared
import Foundation
import os.log

enum UITestEnvironment {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "App.Lifecycle")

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

    static var shouldSeedDiaryFixture: Bool {
        argument(.seedDiaryFixture)
    }

    static var undoWindowMs: Duration {
        guard let raw = environment(.undoWindowMs), let ms = Int(raw), ms > 0 else {
            return .seconds(4)
        }
        return .milliseconds(ms)
    }

    static var mockUsernameAvailable: Bool {
        argument(.mockUsernameAvailable)
    }

    static var shouldMockOffSearchResults: Bool {
        argument(.mockOffSearchResults)
    }

    static var offSearchFixture: OFFSearchResponse {
        let products: [OFFProduct] = [
            OFFProduct(
                code: "fixture-off-0",
                productName: "Mock OFF Apple",
                productNameEn: "Mock OFF Apple",
                productNameLocalized: nil,
                brands: "MockBrand",
                nutriments: OFFNutriments(
                    energyKcal100g: 52,
                    proteins100g: 0.3,
                    fat100g: 0.2,
                    carbohydrates100g: 14
                ),
                servingSize: nil,
                servingQuantity: 100,
                imageSmallUrl: nil
            ),
            OFFProduct(
                code: "fixture-off-1",
                productName: "Mock OFF Banana",
                productNameEn: "Mock OFF Banana",
                productNameLocalized: nil,
                brands: "MockBrand",
                nutriments: OFFNutriments(
                    energyKcal100g: 89,
                    proteins100g: 1.1,
                    fat100g: 0.3,
                    carbohydrates100g: 23
                ),
                servingSize: nil,
                servingQuantity: 100,
                imageSmallUrl: nil
            ),
            OFFProduct(
                code: "fixture-off-2",
                productName: "Mock OFF Chocolate Bar",
                productNameEn: "Mock OFF Chocolate Bar",
                productNameLocalized: nil,
                brands: "MockBrand",
                nutriments: OFFNutriments(
                    energyKcal100g: 546,
                    proteins100g: 5,
                    fat100g: 31,
                    carbohydrates100g: 60
                ),
                servingSize: nil,
                servingQuantity: 40,
                imageSmallUrl: nil
            )
        ]
        return OFFSearchResponse(
            count: products.count,
            page: 1,
            pageSize: 20,
            pageCount: 1,
            products: products,
            skip: 0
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

    static func diaryFixture(day: String) -> [DiaryEntry] {
        struct FixtureSpec {
            let id: String
            let meal: Meal
            let name: String
            let macros: CachedMacros
        }
        let specs: [FixtureSpec] = [
            FixtureSpec(id: "fixture-b1", meal: .breakfast, name: "Mock Oats", macros: CachedMacros(kcal: 290, p: 10, f: 5, c: 52)),
            FixtureSpec(id: "fixture-b2", meal: .breakfast, name: "Mock Eggs", macros: CachedMacros(kcal: 155, p: 13, f: 11, c: 1)),
            FixtureSpec(id: "fixture-b3", meal: .breakfast, name: "Mock Yoghurt", macros: CachedMacros(kcal: 120, p: 8, f: 5, c: 12)),
            FixtureSpec(id: "fixture-l1", meal: .lunch, name: "Mock Chicken", macros: CachedMacros(kcal: 250, p: 20, f: 8, c: 25)),
            FixtureSpec(id: "fixture-l2", meal: .lunch, name: "Mock Rice", macros: CachedMacros(kcal: 180, p: 4, f: 1, c: 40)),
            FixtureSpec(id: "fixture-d1", meal: .dinner, name: "Mock Salmon", macros: CachedMacros(kcal: 320, p: 25, f: 12, c: 28))
        ]
        return specs.map { spec in
            DiaryEntry(
                id: spec.id,
                day: day,
                meal: spec.meal,
                foodId: nil,
                dishId: nil,
                grams: 100,
                cachedMacros: spec.macros,
                name: spec.name,
                createdAt: nil,
                updatedAt: nil
            )
        }
    }

    static func logSnapshot() {
        guard isRunningUITests else { return }
        let args = ProcessInfo.processInfo.arguments
            .filter { $0.hasPrefix("--") }
            .joined(separator: " ")
        logger.info("UITest snapshot — args: \(args, privacy: .public)")
    }

    private static func argument(_ key: UITestLaunchArgument) -> Bool {
        ProcessInfo.processInfo.arguments.contains(key.rawValue)
    }

    private static func environment(_ key: UITestLaunchEnvironment) -> String? {
        let raw = ProcessInfo.processInfo.environment[key.rawValue]
        guard let raw, !raw.isEmpty else { return nil }
        return raw
    }
}
