import Foundation
import OSLog

@Observable
final nonisolated class ProductFormViewModel {

    enum Basis: Hashable {
        case hundred
        case serving
    }

    enum Problem: Equatable {
        case noName
        case noServingSize
        case noCalories

        var text: String {
            switch self {
            case .noName: String(localized: "Enter a name")
            case .noServingSize: String(localized: "Enter the size of a serving")
            case .noCalories: String(localized: "Enter the calories")
            }
        }
    }

    struct Details: Equatable {
        var name: String
        var brand: String
        var isLiquid: Bool
        var servingSize = ""
    }

    struct Numbers: Equatable {
        var kcal = ""
        var protein = ""
        var fat = ""
        var carbs = ""
    }

    private static let logger: Logger = .caloriest(.addFood)

    var details: Details
    var numbers: Numbers
    var saveFailed = false
    private(set) var basis: Basis = .hundred
    private(set) var saving = false

    private let original: Food
    private let foodId: String?
    private let known: ProxyMacros?
    private let untouched: Details
    private let foodRepository: FoodRepositoryProtocol
    private var saved = false

    convenience init(prefill: ProductPrefill, foodRepository: FoodRepositoryProtocol = RepositoryFactory.foodRepository()) {
        let blank = Food(
            id: nil,
            name: prefill.name ?? "",
            brand: prefill.brand,
            barcode: prefill.barcode,
            per100g: .zero,
            defaultServingG: nil,
            source: .userCreated,
            isLiquid: prefill.isLiquid ?? false,
            emoji: nil,
            imageURL: prefill.imageURL,
            createdAt: nil,
            updatedAt: nil
        )
        self.init(original: blank, foodId: nil, known: prefill.per100g, foodRepository: foodRepository)
    }

    convenience init(
        editing food: Food,
        foodId: String,
        foodRepository: FoodRepositoryProtocol = RepositoryFactory.foodRepository()
    ) {
        let macros = food.per100g
        let known = macros.areMacrosUnknown
            ? ProxyMacros(kcal: macros.kcal, protein: nil, fat: nil, carbs: nil)
            : ProxyMacros(kcal: macros.kcal, protein: macros.p, fat: macros.f, carbs: macros.c)
        self.init(original: food, foodId: foodId, known: known, foodRepository: foodRepository)
    }

    private init(original: Food, foodId: String?, known: ProxyMacros?, foodRepository: FoodRepositoryProtocol) {
        self.original = original
        self.foodId = foodId
        self.known = known
        self.foodRepository = foodRepository
        untouched = Details(
            name: original.name,
            brand: original.brand ?? "",
            isLiquid: original.isLiquid ?? false,
            servingSize: original.defaultServingG.map { $0 > 0 ? MacroFormat.oneDecimal($0) : "" } ?? ""
        )
        details = untouched
        numbers = Self.numbers(known, factor: 1)
    }

    var isEditing: Bool {
        foodId != nil
    }

    var changesNutrition: Bool {
        per100g != original.per100g || details.isLiquid != untouched.isLiquid
    }

    var asksAboutPastEntries: Bool {
        isEditing && changesNutrition
    }

    var hasUnsavedWork: Bool {
        !saved && (details != untouched || numbers != knownNumbers)
    }

    var problem: Problem? {
        if details.name.trimmedNonEmpty == nil { return .noName }
        if basis == .serving, servingGrams == nil { return .noServingSize }
        return Double(numbers.kcal) == nil ? .noCalories : nil
    }

    var basisGrams: Double {
        basis == .serving ? servingGrams ?? 0 : 100
    }

    var per100g: CachedMacros {
        CachedMacros(
            kcal: per100(\.kcal, known?.kcal),
            p: per100(\.protein, known?.protein),
            f: per100(\.fat, known?.fat),
            c: per100(\.carbs, known?.carbs)
        )
    }

    var doubt: FoodNumbersCheck.Doubt? {
        guard changesNutrition || !isEditing else { return nil }
        return FoodNumbersCheck.doubt(per100g: per100g, isLiquid: details.isLiquid)
    }

    func setBasis(_ value: Basis) {
        keepingKnownNumbers { basis = value }
    }

    func setServingSize(_ text: String) {
        keepingKnownNumbers { details.servingSize = text }
    }

    @MainActor
    func save(uid: String, updatesPastEntries: Bool = false) async -> SavedProduct? {
        guard !saving, !saved, problem == nil else { return nil }
        saving = true
        defer { saving = false }
        var food = original
        food.name = details.name.trimmed
        food.brand = details.brand.trimmedNonEmpty
        food.per100g = per100g
        food.isLiquid = details.isLiquid
        if basis == .serving {
            food.defaultServingG = servingGrams
        }
        do {
            let savedId = try await write(food, updatesPastEntries: updatesPastEntries, uid: uid)
            saved = true
            return SavedProduct(foodId: savedId, food: food, updatedPastEntries: updatesPastEntries)
        } catch {
            Self.logger.error("[AddFood] ProductForm.save failed: \(error.localizedDescription, privacy: .public)")
            saveFailed = true
            return nil
        }
    }

    @MainActor
    private func write(_ food: Food, updatesPastEntries: Bool, uid: String) async throws -> String {
        guard let foodId else { return try await foodRepository.saveCustomFood(food, uid: uid) }
        let edit = ProductEdit(
            name: food.name,
            brand: food.brand,
            isLiquid: food.isLiquid ?? false,
            per100g: food.per100g,
            defaultServingG: food.defaultServingG
        )
        try await foodRepository.updateProduct(
            foodIdPath: "foods/\(foodId)",
            to: edit,
            updatesPastEntries: updatesPastEntries,
            uid: uid
        )
        return foodId
    }

    private var servingGrams: Double? {
        guard details.servingSize != untouched.servingSize else {
            return original.defaultServingG.flatMap { $0 > 0 ? $0 : nil }
        }
        return Double(details.servingSize).flatMap { $0 >= PortionClamp.portion.minGrams ? $0 : nil }
    }

    private var knownNumbers: Numbers {
        Self.numbers(known, factor: basisGrams / 100)
    }

    private func per100(_ text: KeyPath<Numbers, String>, _ known: Double?) -> Double {
        if let known, numbers[keyPath: text] == knownNumbers[keyPath: text] {
            return known
        }
        guard basisGrams > 0 else { return 0 }
        return (Double(numbers[keyPath: text]) ?? 0) * 100 / basisGrams
    }

    private func keepingKnownNumbers(_ change: () -> Void) {
        let before = knownNumbers
        change()
        let after = knownNumbers
        let fields: [WritableKeyPath<Numbers, String>] = [\.kcal, \.protein, \.fat, \.carbs]
        for field in fields where numbers[keyPath: field] == before[keyPath: field] {
            numbers[keyPath: field] = after[keyPath: field]
        }
    }

    private static func numbers(_ known: ProxyMacros?, factor: Double) -> Numbers {
        guard let known, factor > 0 else { return Numbers() }
        func text(_ value: Double?) -> String {
            value.map { MacroFormat.oneDecimal($0 * factor) } ?? ""
        }
        return Numbers(kcal: text(known.kcal), protein: text(known.protein), fat: text(known.fat), carbs: text(known.carbs))
    }
}
