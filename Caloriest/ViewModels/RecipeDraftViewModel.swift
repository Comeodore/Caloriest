import Foundation
import OSLog

@Observable
final nonisolated class RecipeDraftViewModel {

    enum SaveError: Error, Equatable, LocalizedError {
        case commitFailed(String)

        var errorDescription: String? {
            switch self {
            case let .commitFailed(message):
                "Couldn't save. \(message)"
            }
        }
    }

    struct Row: Identifiable, Equatable {

        let rowId: UUID
        var ingredientId: String?
        var name: String
        var brand: String?
        var gramsText: String
        var per100g: CachedMacros
        var isLiquid: Bool
        var emoji: String?
        var imageURL: String?
        var barcode: String?
        var source: FoodSource?

        var id: UUID {
            rowId
        }

        var gramsValue: Double? {
            guard !gramsText.isEmpty, let parsed = Double(gramsText) else { return nil }
            return parsed
        }

        var kcalForGrams: Double? {
            guard let gramsValue else { return nil }
            return gramsValue / 100.0 * per100g.kcal
        }

        var isInvalid: Bool {
            guard let gramsValue else { return false }
            return !RecipeMath.gramsRange.contains(gramsValue)
        }

        var isFilled: Bool {
            guard let gramsValue else { return false }
            return RecipeMath.gramsRange.contains(gramsValue)
        }

        var identity: IngredientIdentity {
            IngredientIdentity(barcode: barcode, name: name, brand: brand)
        }
    }

    struct PendingRowDeletion: Identifiable {

        let id: UUID
        let row: Row
        let index: Int
    }

    private struct RowSignature: Equatable {
        let name: String
        let brand: String?
        let gramsText: String
    }

    private struct Signature: Equatable {
        let name: String
        let isLiquid: Bool
        let cookedWeightG: Double?
        let rows: [RowSignature]
    }

    static let nameMaxLength = 60
    static let maxGramsDigits = 4
    static let maxCookedDigits = 5

    private static let logger: Logger = .caloriest(.recipe)

    var name: String
    var isLiquid: Bool
    private(set) var rows: [Row]
    private(set) var cookedWeightText: String
    private(set) var cookedWeightG: Double?
    private(set) var highlightedRowId: UUID?
    private(set) var pendingRowDeletion: PendingRowDeletion?
    private(set) var saving: Bool = false
    private(set) var saveError: SaveError?
    private(set) var cookedRevertPulse: Int = 0

    private let editingDish: Dish?
    private let emojiSeed: String?
    private let baseline: Signature
    private let dishRepository: DishRepositoryProtocol
    private var highlightTask: Task<Void, Never>?
    private var rowDeletionTask: Task<Void, Never>?

    init(dishRepository: DishRepositoryProtocol = RepositoryFactory.dishRepository()) {
        self.dishRepository = dishRepository
        editingDish = nil
        emojiSeed = nil
        name = ""
        isLiquid = false
        rows = []
        cookedWeightText = ""
        cookedWeightG = nil
        baseline = Self.signature(name: "", isLiquid: false, cookedWeightG: nil, rows: [])
        Self.logger.info("[Recipe] RecipeDraftViewModel.init mode=create")
    }

    init(dish: Dish, dishRepository: DishRepositoryProtocol = RepositoryFactory.dishRepository()) {
        self.dishRepository = dishRepository
        editingDish = dish
        emojiSeed = dish.emoji
        name = dish.name
        isLiquid = dish.isLiquid ?? false
        let loadedRows = dish.ingredients.map(Row.init(snapshot:))
        rows = loadedRows
        cookedWeightG = dish.cookedWeightG
        cookedWeightText = dish.cookedWeightG.map(Self.weightText(from:)) ?? ""
        baseline = Self.signature(
            name: dish.name,
            isLiquid: dish.isLiquid ?? false,
            cookedWeightG: dish.cookedWeightG,
            rows: loadedRows
        )
        Self.logger
            .info(
                "[Recipe] RecipeDraftViewModel.init mode=edit dishId=\(dish.id ?? "—", privacy: .private) rows=\(loadedRows.count, privacy: .public)"
            )
    }

    var isEditing: Bool {
        editingDish != nil
    }

    var portions: [RecipeIngredientPortion] {
        rows.map { RecipeIngredientPortion(grams: $0.gramsValue ?? 0, per100g: $0.per100g) }
    }

    var rawWeight: Double {
        RecipeMath.rawWeight(of: portions)
    }

    var totals: CachedMacros {
        RecipeMath.totals(of: portions)
    }

    var effectiveWeight: Double {
        RecipeMath.effectiveWeight(rawWeight: rawWeight, cookedWeightG: cookedWeightG)
    }

    var per100g: CachedMacros {
        RecipeMath.per100g(totals: totals, effectiveWeight: effectiveWeight)
    }

    var isFixed: Bool {
        RecipeMath.isFixed(cookedWeightG: cookedWeightG)
    }

    var cookedDraftValue: Double? {
        guard !cookedWeightText.isEmpty else { return nil }
        return Double(cookedWeightText)
    }

    var cookedDraftWarn: Bool {
        guard let typed = cookedDraftValue else { return false }
        return !isPlausibleCooked(typed)
    }

    var canProceedFromName: Bool {
        name.trimmedNonEmpty != nil
    }

    var canProceedFromIngredients: Bool {
        !rows.isEmpty
            && rows.count <= RecipeMath.ingredientCountRange.upperBound
            && rows.allSatisfy(\.isFilled)
    }

    var canSave: Bool {
        canProceedFromName && canProceedFromIngredients
    }

    var isDirty: Bool {
        Self.signature(name: name, isLiquid: isLiquid, cookedWeightG: cookedWeightG, rows: rows) != baseline
    }

    func appendIngredients(_ ingredients: [Ingredient]) {
        let newRows = ingredients.map(Row.init(history:))
        rows.append(contentsOf: newRows)
        Self.logger
            .info("[Recipe] draft.appendIngredients count=\(newRows.count, privacy: .public) total=\(self.rows.count, privacy: .public)")
    }

    func linkRow(_ rowId: UUID, toIngredientId ingredientId: String) {
        guard let index = rows.firstIndex(where: { $0.rowId == rowId }) else { return }
        guard rows[index].ingredientId == nil else { return }
        rows[index].ingredientId = "\(FirestorePaths.ingredientsCollection)/\(ingredientId)"
        Self.logger.info("[Recipe] draft.linkRow ingredientId=\(ingredientId, privacy: .private)")
    }

    func setGrams(rowId: UUID, text: String) {
        guard let index = rows.firstIndex(where: { $0.rowId == rowId }) else { return }
        let sanitized = Self.sanitizedGrams(text)
        guard rows[index].gramsText != sanitized else { return }
        rows[index].gramsText = sanitized
    }

    func deleteRow(rowId: UUID) {
        guard let index = rows.firstIndex(where: { $0.rowId == rowId }) else { return }
        let row = rows.remove(at: index)
        rowDeletionTask?.cancel()
        let pendingId = UUID()
        pendingRowDeletion = PendingRowDeletion(id: pendingId, row: row, index: index)
        Self.logger
            .info("[Recipe] draft.deleteRow name=\(row.name, privacy: .public) remaining=\(self.rows.count, privacy: .public)")
        let window: Duration = .seconds(4)
        rowDeletionTask = Task { @MainActor in
            try? await Task.sleep(for: window)
            if Task.isCancelled { return }
            guard self.pendingRowDeletion?.id == pendingId else { return }
            Self.logger.info("[Recipe] draft.deleteRow expired name=\(row.name, privacy: .public)")
            self.pendingRowDeletion = nil
        }
    }

    func undoRowDeletion() {
        guard let pending = pendingRowDeletion else { return }
        rowDeletionTask?.cancel()
        rowDeletionTask = nil
        pendingRowDeletion = nil
        rows.insert(pending.row, at: min(pending.index, rows.count))
        Self.logger.info("[Recipe] draft.undoRowDeletion name=\(pending.row.name, privacy: .public)")
    }

    func row(matching identity: IngredientIdentity) -> Row? {
        rows.first { $0.identity.matches(identity) }
    }

    func highlightRow(_ rowId: UUID) {
        highlightTask?.cancel()
        highlightedRowId = rowId
        Self.logger.info("[Recipe] draft.highlightRow rowId=\(rowId.uuidString, privacy: .public)")
        highlightTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1400))
            if Task.isCancelled { return }
            self.highlightedRowId = nil
        }
    }

    func setCookedText(_ raw: String) {
        let sanitized = Self.sanitizedCooked(raw)
        if cookedWeightText != sanitized {
            cookedWeightText = sanitized
        }
        if sanitized.isEmpty {
            if cookedWeightG != nil {
                cookedWeightG = nil
                Self.logger.info("[Recipe] draft.cooked cleared → fixed")
            }
            return
        }
        guard let parsed = Double(sanitized) else { return }
        if isPlausibleCooked(parsed), cookedWeightG != parsed {
            cookedWeightG = parsed
            Self.logger.info("[Recipe] draft.cooked commit value=\(parsed, privacy: .public)")
        }
    }

    func commitCookedOnBlur() {
        guard !cookedWeightText.isEmpty else {
            if cookedWeightG != nil {
                cookedWeightG = nil
                Self.logger.info("[Recipe] draft.cooked cleared on blur → fixed")
            }
            return
        }
        guard let parsed = Double(cookedWeightText), isPlausibleCooked(parsed) else {
            cookedRevertPulse &+= 1
            let reverted = cookedWeightG.map(Self.weightText(from:)) ?? ""
            Self.logger
                .info(
                    "[Recipe] draft.cooked revert typed=\(self.cookedWeightText, privacy: .public) → \(reverted.isEmpty ? "empty" : reverted, privacy: .public)"
                )
            cookedWeightText = reverted
            return
        }
        cookedWeightG = parsed
    }

    func buildDish() -> Dish {
        let snapshots = rows.map { row in
            DishIngredient(
                ingredientId: row.ingredientId,
                name: row.name,
                brand: row.brand,
                grams: row.gramsValue ?? 0,
                per100g: row.per100g,
                isLiquid: row.isLiquid,
                emoji: row.emoji,
                imageURL: row.imageURL,
                source: row.source
            )
        }
        return Dish(
            id: editingDish?.id,
            name: name.trimmed,
            emoji: emojiSeed ?? rows.first?.emoji,
            ingredients: snapshots,
            rawWeightG: rawWeight,
            cookedWeightG: cookedWeightG,
            totals: totals,
            per100g: per100g,
            isLiquid: isLiquid,
            createdAt: editingDish?.createdAt,
            updatedAt: nil
        )
    }

    @MainActor
    func save(uid: String, history: [Ingredient]) async -> Bool {
        guard canSave else {
            Self.logger.info("[Recipe] draft.save blocked canSave=false")
            return false
        }
        saving = true
        saveError = nil
        let dish = buildDish()
        Self.logger
            .info(
                "[Recipe] draft.save start uid=\(uid, privacy: .private) editing=\(self.isEditing, privacy: .public) rows=\(self.rows.count, privacy: .public) cooked=\(self.cookedWeightG != nil, privacy: .public)"
            )
        do {
            let dishId = try await dishRepository.saveDishUpsertingIngredients(dish: dish, history: history, uid: uid)
            saving = false
            Self.logger.notice("[Recipe] draft.save success dishId=\(dishId, privacy: .private)")
            return true
        } catch {
            saving = false
            saveError = .commitFailed(error.localizedDescription)
            Self.logger.error("[Recipe] draft.save failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    private func isPlausibleCooked(_ value: Double) -> Bool {
        RecipeMath.cookedWeightRange.contains(value) && !RecipeMath.cookedWarn(cooked: value, raw: rawWeight)
    }

    private static func signature(
        name: String,
        isLiquid: Bool,
        cookedWeightG: Double?,
        rows: [Row]
    ) -> Signature {
        Signature(
            name: name,
            isLiquid: isLiquid,
            cookedWeightG: cookedWeightG,
            rows: rows.map { RowSignature(name: $0.name, brand: $0.brand, gramsText: $0.gramsText) }
        )
    }

    static func sanitizedGrams(_ text: String) -> String {
        NumericSanitizer.sanitize(text, maxIntDigits: maxGramsDigits, precision: 1)
    }

    static func sanitizedCooked(_ text: String) -> String {
        NumericSanitizer.sanitize(text, maxIntDigits: maxCookedDigits, precision: 1)
    }

    static func weightText(from value: Double) -> String {
        MacroFormat.oneDecimal(value)
    }
}

extension RecipeDraftViewModel: Hashable {

    static func == (lhs: RecipeDraftViewModel, rhs: RecipeDraftViewModel) -> Bool {
        lhs === rhs
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }
}

extension RecipeDraftViewModel.Row {

    init(history ingredient: Ingredient) {
        self.init(
            rowId: UUID(),
            ingredientId: ingredient.id.map { "\(FirestorePaths.ingredientsCollection)/\($0)" },
            name: ingredient.name,
            brand: ingredient.brand,
            gramsText: "",
            per100g: ingredient.per100g,
            isLiquid: ingredient.isLiquid ?? false,
            emoji: ingredient.emoji,
            imageURL: ingredient.imageURL,
            barcode: ingredient.barcode,
            source: ingredient.source
        )
    }

    init(snapshot: DishIngredient) {
        self.init(
            rowId: UUID(),
            ingredientId: snapshot.ingredientId,
            name: snapshot.name,
            brand: snapshot.brand,
            gramsText: RecipeDraftViewModel.weightText(from: snapshot.grams),
            per100g: snapshot.per100g,
            isLiquid: snapshot.isLiquid ?? false,
            emoji: snapshot.emoji,
            imageURL: snapshot.imageURL,
            barcode: nil,
            source: snapshot.source
        )
    }
}
