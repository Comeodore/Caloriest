import Foundation

nonisolated enum RecipeIngredientsProblem: Equatable {

    case noIngredients
    case missingAmount(rowId: UUID, name: String, isLiquid: Bool)
    case amountOutOfRange(rowId: UUID, name: String, isLiquid: Bool)
    case tooMany

    var rowId: UUID? {
        switch self {
        case let .missingAmount(rowId, _, _), let .amountOutOfRange(rowId, _, _): rowId
        case .noIngredients, .tooMany: nil
        }
    }

    var message: String {
        switch self {
        case .noIngredients:
            return String(localized: "Add at least one ingredient")
        case let .missingAmount(_, name, isLiquid):
            return isLiquid
                ? String(localized: "Enter the ml for \(name)")
                : String(localized: "Enter the grams for \(name)")
        case let .amountOutOfRange(_, name, isLiquid):
            let limit = Int(RecipeMath.gramsRange.upperBound)
            return isLiquid
                ? String(localized: "Enter 1 to \(limit) ml for \(name)")
                : String(localized: "Enter 1 to \(limit) g for \(name)")
        case .tooMany:
            return String(localized: "A recipe can have up to \(RecipeMath.ingredientCountRange.upperBound) ingredients")
        }
    }
}

nonisolated extension RecipeDraftViewModel {

    struct RowAttention: Equatable {

        let rowId: UUID
        let alreadyAddedName: String?
    }

    var ingredientsProblem: RecipeIngredientsProblem? {
        guard !rows.isEmpty else { return .noIngredients }
        if let row = rows.first(where: { !$0.isFilled }) {
            guard let grams = row.gramsValue, grams > 0 else {
                return .missingAmount(rowId: row.rowId, name: row.name, isLiquid: row.isLiquid)
            }
            return .amountOutOfRange(rowId: row.rowId, name: row.name, isLiquid: row.isLiquid)
        }
        return rows.count > RecipeMath.ingredientCountRange.upperBound ? .tooMany : nil
    }

    func nextRowToFill(after rowId: UUID?) -> UUID? {
        guard let index = rows.firstIndex(where: { $0.rowId == rowId }), rows[index].isFilled else { return nil }
        let following = rows[index...] + rows[..<index]
        return following.first { $0.gramsText.isEmpty }?.rowId
    }
}
