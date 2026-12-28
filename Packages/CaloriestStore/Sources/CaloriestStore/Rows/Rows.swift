import Foundation
import GRDB

public nonisolated struct Profile: SyncedRow {

    public static let table = SyncedTable.profiles
    public static let keyColumn = "singleton"
    public static let fieldsSentTogether: [Set<String>] = [
        ["goal", "targetWeightKg", "pacePercent"],
        ["manualKcal", "manualProteinG", "manualFatG", "manualCarbsG"]
    ]

    public var displayName: String?
    public var sex: Sex
    public var dateOfBirth: CalendarDay
    public var heightCm: Double
    public var activity: ActivityLevel
    public var goal: Goal
    public var targetWeightKg: Double?
    public var pacePercent: Int?
    public internal(set) var manualKcal: Int?
    public internal(set) var manualProteinG: Double?
    public internal(set) var manualFatG: Double?
    public internal(set) var manualCarbsG: Double?
    public internal(set) var calculatedForKg: Double?

    public init(
        displayName: String?,
        sex: Sex,
        dateOfBirth: CalendarDay,
        heightCm: Double,
        activity: ActivityLevel,
        goal: Goal,
        targetWeightKg: Double?,
        pacePercent: Int?
    ) {
        self.displayName = displayName?.trimmedNonEmpty
        self.sex = sex
        self.dateOfBirth = dateOfBirth
        self.heightCm = heightCm
        self.activity = activity
        self.goal = goal
        self.targetWeightKg = targetWeightKg
        self.pacePercent = pacePercent
    }

    public var key: OnlyRow {
        OnlyRow()
    }

    public var manualTarget: DayTarget? {
        get {
            guard let manualKcal,
                  let macros = Macros(protein: manualProteinG, fat: manualFatG, carbs: manualCarbsG) else { return nil }
            return DayTarget(kcal: manualKcal, macros: macros)
        }
        set {
            manualKcal = newValue?.kcal
            manualProteinG = newValue?.macros.protein
            manualFatG = newValue?.macros.fat
            manualCarbsG = newValue?.macros.carbs
        }
    }

    public func rounded() -> Profile {
        var copy = self
        copy.heightCm = heightCm.rounded(places: 1)
        copy.targetWeightKg = targetWeightKg?.rounded(places: 1)
        copy.manualProteinG = manualProteinG?.rounded(places: 3)
        copy.manualFatG = manualFatG?.rounded(places: 3)
        copy.manualCarbsG = manualCarbsG?.rounded(places: 3)
        copy.calculatedForKg = calculatedForKg?.rounded(places: 1)
        return copy
    }
}

public nonisolated struct DayTarget: Hashable, Sendable {

    static let macroToleranceG = 0.05

    public var kcal: Int
    public var macros: Macros

    public init(kcal: Int, macros: Macros) {
        self.kcal = kcal
        self.macros = macros
    }

    func isSame(as other: DayTarget) -> Bool {
        kcal == other.kcal
            && abs(macros.protein - other.macros.protein) < Self.macroToleranceG
            && abs(macros.fat - other.macros.fat) < Self.macroToleranceG
            && abs(macros.carbs - other.macros.carbs) < Self.macroToleranceG
    }
}

public nonisolated struct CalculatedTarget: Equatable, Sendable {

    public let target: DayTarget
    public let forKg: Double

    public init(target: DayTarget, forKg: Double) {
        self.target = target
        self.forKg = forKg
    }
}

public nonisolated struct DailyTarget: SyncedRow {

    public static let table = SyncedTable.dailyTargets
    public static let keyColumn = "firstDay"
    public static let isSentWhole = true

    public let firstDay: CalendarDay
    var kcal: Int
    var proteinG: Double
    var fatG: Double
    var carbsG: Double

    init(firstDay: CalendarDay, target: DayTarget) {
        self.firstDay = firstDay
        kcal = target.kcal
        proteinG = target.macros.protein
        fatG = target.macros.fat
        carbsG = target.macros.carbs
    }

    public var key: CalendarDay {
        firstDay
    }

    public var target: DayTarget {
        DayTarget(kcal: kcal, macros: Macros(protein: proteinG, fat: fatG, carbs: carbsG))
    }

    public func rounded() -> DailyTarget {
        var copy = self
        copy.proteinG = proteinG.rounded(places: 3)
        copy.fatG = fatG.rounded(places: 3)
        copy.carbsG = carbsG.rounded(places: 3)
        return copy
    }
}

public nonisolated struct Weight: SyncedRow {

    public static let table = SyncedTable.weights
    public static let keyColumn = "day"
    public static let isSentWhole = true

    public let day: CalendarDay
    public var kg: Double

    public var key: CalendarDay {
        day
    }

    public func rounded() -> Weight {
        Weight(day: day, kg: kg.rounded(places: 1))
    }
}

public nonisolated struct Measurements: SyncedRow {

    public enum Field: String, CaseIterable, CodingKey, Sendable {
        case neckCm
        case shouldersCm
        case chestCm
        case waistCm
        case hipsCm
        case bicepsLeftCm
        case bicepsRightCm
        case forearmLeftCm
        case forearmRightCm
        case wristLeftCm
        case wristRightCm
        case thighLeftCm
        case thighRightCm
        case calfLeftCm
        case calfRightCm
    }

    private enum KeyField: CodingKey {
        case day
    }

    public static let table = SyncedTable.measurements
    public static let keyColumn = "day"
    public static let isSentWhole = true

    public let day: CalendarDay
    public var values: [Field: Double]

    public init(day: CalendarDay, values: [Field: Double]) {
        self.day = day
        self.values = values
    }

    public var key: CalendarDay {
        day
    }

    public func rounded() -> Measurements {
        Measurements(day: day, values: values.mapValues { $0.rounded(places: 1) })
    }

    public init(from decoder: Decoder) throws {
        day = try decoder.container(keyedBy: KeyField.self).decode(CalendarDay.self, forKey: .day)
        values = [:]
        let fields = try decoder.container(keyedBy: Field.self)
        for field in Field.allCases {
            values[field] = try fields.decodeIfPresent(Double.self, forKey: field)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var key = encoder.container(keyedBy: KeyField.self)
        try key.encode(day, forKey: .day)
        var fields = encoder.container(keyedBy: Field.self)
        for field in Field.allCases {
            try fields.encodeIfPresent(values[field], forKey: field)
        }
    }
}

public nonisolated struct Food: SyncedRow, Identifiable {

    public static let table = SyncedTable.foods
    public static let keyColumn = "id"
    public static let fieldsSentTogether: [Set<String>] = [
        ["kcalPer100", "proteinPer100", "fatPer100", "carbsPer100"],
        ["catalogSlug", "hasImage"]
    ]

    public let id: UUID
    public var inLibrary: Bool
    public var name: String
    public var brand: String?
    public var source: FoodSource?
    public var catalogSlug: String?
    public var hasImage: Bool
    public var barcode: String?
    public var isLiquid: Bool
    var kcalPer100: Double
    var proteinPer100: Double?
    var fatPer100: Double?
    var carbsPer100: Double?
    public var servingG: Double?
    public var packageG: Double?
    public var lastUsedInRecipeAt: Instant?
    public let createdAt: Instant

    public var key: UUID {
        id
    }

    public var per100: Nutrition {
        get {
            Nutrition(kcal: kcalPer100, macros: Macros(protein: proteinPer100, fat: fatPer100, carbs: carbsPer100))
        }
        set {
            kcalPer100 = newValue.kcal
            proteinPer100 = newValue.macros?.protein
            fatPer100 = newValue.macros?.fat
            carbsPer100 = newValue.macros?.carbs
        }
    }

    public func rounded() -> Food {
        var copy = self
        copy.kcalPer100 = kcalPer100.rounded(places: 3)
        copy.proteinPer100 = proteinPer100?.rounded(places: 3)
        copy.fatPer100 = fatPer100?.rounded(places: 3)
        copy.carbsPer100 = carbsPer100?.rounded(places: 3)
        copy.servingG = servingG?.rounded(places: 1)
        copy.packageG = packageG?.rounded(places: 1)
        return copy
    }
}

public nonisolated struct Recipe: SyncedRow, Identifiable {

    public struct Ingredient: Codable, Hashable, Identifiable, Sendable {

        public let id: UUID
        public var foodId: UUID
        public var grams: Double
    }

    public static let table = SyncedTable.recipes
    public static let keyColumn = "id"

    public let id: UUID
    public var inLibrary: Bool
    public var name: String
    public var description: String?
    public var photoId: String?
    public var isLiquid: Bool
    public var cookedWeightG: Double?
    public let createdAt: Instant
    public var ingredients: [Ingredient]
    public internal(set) var isReceived = false
    public internal(set) var authorName: String?

    public var key: UUID {
        id
    }

    public func rounded() -> Recipe {
        var copy = self
        copy.cookedWeightG = cookedWeightG?.rounded(places: 1)
        for index in ingredients.indices {
            copy.ingredients[index].grams = ingredients[index].grams.rounded(places: 1)
        }
        return copy
    }
}

public nonisolated struct DiaryEntry: SyncedRow, Identifiable {

    public static let table = SyncedTable.diaryEntries
    public static let keyColumn = "id"
    public static let fieldsSentTogether: [Set<String>] = [["grams", "kcal", "proteinG", "fatG", "carbsG"]]

    public let id: UUID
    public let day: CalendarDay
    public var meal: Meal
    public let foodId: UUID?
    public let recipeId: UUID?
    public var grams: Double
    var kcal: Double
    var proteinG: Double?
    var fatG: Double?
    var carbsG: Double?
    public let createdAt: Instant

    public var key: UUID {
        id
    }

    public var nutrition: Nutrition {
        get {
            Nutrition(kcal: kcal, macros: Macros(protein: proteinG, fat: fatG, carbs: carbsG))
        }
        set {
            kcal = newValue.kcal
            proteinG = newValue.macros?.protein
            fatG = newValue.macros?.fat
            carbsG = newValue.macros?.carbs
        }
    }

    public func rounded() -> DiaryEntry {
        var copy = self
        copy.grams = grams.rounded(places: 1)
        copy.kcal = kcal.rounded(places: 3)
        copy.proteinG = proteinG?.rounded(places: 3)
        copy.fatG = fatG?.rounded(places: 3)
        copy.carbsG = carbsG?.rounded(places: 3)
        return copy
    }
}
