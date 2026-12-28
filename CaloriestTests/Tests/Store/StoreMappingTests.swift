import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class StoreMappingTests: BaseTestCase {

    private let lowerCaseId = "ab12cd34-ef56-4a78-9b01-23456789abcd"
    private let upperCaseId = "AB12CD34-EF56-4A78-9B01-23456789ABCD"

    func test_rowId_readsAReferenceWrittenAsFoodsSlashId() throws {
        let id = try XCTUnwrap(UUID(uuidString: lowerCaseId))

        XCTAssertEqual(RowID.uuid("foods/\(upperCaseId)"), id,
                       "A reference that still arrives as foods/<id> is read too (RowID.uuid).")
        XCTAssertEqual(RowID.uuid("ingredients/\(upperCaseId)"), id,
                       "Recipe ingredients were referenced as ingredients/<id>; the id after the slash is the row.")
    }

    func test_unknownMacros_inTheApp_areNilInTheStore() {
        let unknown = CachedMacros(kcal: 250, p: 0, f: 0, c: 0)

        XCTAssertNil(unknown.nutrition.macros,
                     "All three macros 0 with kcal above 0 is 'unknown', stored as no macros.")
        XCTAssertEqual(unknown.nutrition.kcal, 250, "The calories of a product without macros are kept.")
    }

    func test_unknownMacros_inTheStore_areThreeZerosWithKcalInTheApp() {
        let shown = CachedMacros(Nutrition(kcal: 250, macros: nil))

        XCTAssertEqual(shown, CachedMacros(kcal: 250, p: 0, f: 0, c: 0),
                       "In the screens' models unknown macros stay three zeros with kcal above 0.")
        XCTAssertTrue(shown.areMacrosUnknown, "This is the shape the app shows '—' for.")
    }

    func test_oneKnownMacro_keepsAllThreeKnown() {
        let butter = CachedMacros(kcal: 717, p: 0, f: 81, c: 0)

        XCTAssertEqual(butter.nutrition.macros, Macros(protein: 0, fat: 81, carbs: 0),
                       "Only all three zeros mean 'unknown'. A product with fat and no protein has honest zeros.")
    }

    func test_honestZeroProduct_staysKnownZeros() {
        let water = CachedMacros(kcal: 0, p: 0, f: 0, c: 0)

        XCTAssertEqual(water.nutrition.macros, Macros(protein: 0, fat: 0, carbs: 0),
                       "0 kcal with 0/0/0 is a real product (water): its macros are known zeros, not 'unknown'.")
        XCTAssertEqual(CachedMacros(Nutrition(kcal: 0, macros: .zero)), water, "Known zeros are read back as zeros.")
        XCTAssertFalse(CachedMacros(Nutrition(kcal: 0, macros: .zero)).areMacrosUnknown,
                       "Water must show 0 g, not '—'.")
    }

    func test_meals_haveTheSameFourNamesOnBothSides() {
        let names = Meal.allCases.map(\.row.rawValue)

        XCTAssertEqual(names, ["breakfast", "lunch", "dinner", "snacks"],
                       "Meal.other becomes .snacks. The store's meals are breakfast, lunch, dinner, snacks.")
        XCTAssertEqual(Meal.snacks.rawValue, "snacks", "The fourth meal is 'snacks' in the app's model too.")
    }

    func test_meals_readBackAsThemselves() {
        for meal in Meal.allCases {
            XCTAssertEqual(Meal(meal.row), meal, "\(meal) must come back from the store as itself.")
        }
        XCTAssertEqual(Meal(CaloriestStore.Meal.snacks), .snacks, "The store's fourth meal is the app's Snacks.")
    }

    func test_sources_areWrittenWithTheStoresNames() {
        XCTAssertEqual(FoodSource.userCreated.row.rawValue, "user_created", "The user's own product is 'user_created'.")
        XCTAssertEqual(FoodSource.zakaz.row.rawValue, "zakaz")
        XCTAssertEqual(FoodSource.silpo.row.rawValue, "silpo")
        XCTAssertEqual(FoodSource.off.row.rawValue, "off")
        XCTAssertEqual(FoodSource.gemini.row.rawValue, "gemini")
    }

    func test_sources_theAppKnows_readBackAsThemselves() {
        for source in FoodSource.allCases {
            XCTAssertEqual(FoodSource(source.row), source, "\(source) must come back from the store as itself.")
        }
    }

    func test_measurements_haveTheNamesAndTheLimitOfTheServer() {
        XCTAssertEqual(MeasurementKind.allCases.map(\.row.rawValue), [
            "neckCm", "shouldersCm", "chestCm", "waistCm", "hipsCm", "bicepsLeftCm", "bicepsRightCm", "forearmLeftCm",
            "forearmRightCm", "wristLeftCm", "wristRightCm", "thighLeftCm", "thighRightCm", "calfLeftCm", "calfRightCm"
        ], "A swapped side would be a wrong number.")
        XCTAssertEqual(NumericLimit.girth.range, 5...300)
        XCTAssertEqual(NumericLimit.girth.message, "Enter 5 to 300\(nbsp)cm")
    }

    func test_bodyAnswers_readBackAsThemselves() {
        for sex in Sex.allCases {
            XCTAssertEqual(Sex(sex.row), sex, "\(sex) must come back from the store as itself.")
        }
        for activity in ActivityLevel.allCases {
            XCTAssertEqual(ActivityLevel(activity.row), activity, "\(activity) must come back from the store as itself.")
        }
        for goal in Goal.allCases {
            XCTAssertEqual(Goal(goal.row), goal, "\(goal) must come back from the store as itself.")
        }
    }
}

@MainActor
final class ProfileMappingTests: BaseTestCase {

    private func row(
        goal: CaloriestStore.Goal,
        targetWeightKg: Double?,
        pacePercent: Int?
    ) -> Profile {
        Profile(
            displayName: "Anna",
            sex: .female,
            dateOfBirth: CaloriestStore.CalendarDay(year: 1990, month: 5, day: 17),
            heightCm: 168,
            activity: .light,
            goal: goal,
            targetWeightKg: targetWeightKg,
            pacePercent: pacePercent
        )
    }

    private func profile(goal: Goal, targetKg: Double?, deficitPct: Double?) -> PrivateProfile {
        PrivateProfile(
            displayName: "Anna",
            sex: .female,
            dateOfBirth: CalendarDay(year: 1990, month: 5, day: 17),
            heightCm: 168,
            activity: .light,
            goal: goal,
            targetKg: targetKg,
            deficitPct: deficitPct,
            macroSplit: .default,
            manualDailyKcal: nil,
            manualMacrosG: nil,
            calculatedForKg: nil,
            targetHistory: nil
        )
    }

    func test_everyPaceTheAppOffers_isItsWholePercent() {
        for (fraction, percent) in [(0.05, 5), (0.10, 10), (0.15, 15), (0.20, 20)] {
            XCTAssertEqual(profile(goal: .lose, targetKg: 60, deficitPct: -fraction).row.pacePercent, percent,
                           "Lose stops are 10/15/20 %, gain 5/10/15 %. \(fraction) must be stored as the whole " +
                               "percent \(percent), not one below it.")
        }
    }

    func test_storedGaining_isAPositiveDeficitInTheApp() throws {
        let shown = PrivateProfile(row(goal: .gain, targetWeightKg: 70, pacePercent: 10), targets: [])

        try assertFractionEqual(XCTUnwrap(shown.deficitPct), 0.10)
        XCTAssertEqual(shown.goal, .gain)
    }

    func test_maintain_hasNeitherPaceNorTargetWeightInTheStore() {
        let stored = profile(goal: .maintain, targetKg: 60, deficitPct: -0.15).row

        XCTAssertNil(stored.pacePercent, "Maintain has no pace, also when an older answer is still in the model.")
        XCTAssertNil(stored.targetWeightKg, "Maintain has no target weight (onboarding skips that step).")
    }
}
