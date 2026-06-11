import Foundation
import OSLog

@Observable
final nonisolated class IngredientSelectionViewModel {

    private static let logger: Logger = .caloriest(.recipe)

    var query: String = ""
    private(set) var selectedIds: Set<String> = []

    init() {
        Self.logger.info("[Recipe] IngredientSelectionViewModel.init")
    }

    var hasSelection: Bool {
        !selectedIds.isEmpty
    }

    func isSelected(_ ingredient: Ingredient) -> Bool {
        guard let id = ingredient.id else { return false }
        return selectedIds.contains(id)
    }

    func toggle(_ ingredient: Ingredient) {
        guard let id = ingredient.id else {
            Self.logger.fault("[Recipe] selection.toggle missing ingredient.id name=\(ingredient.name, privacy: .public)")
            return
        }
        if selectedIds.contains(id) {
            selectedIds.remove(id)
        } else {
            selectedIds.insert(id)
        }
        Self.logger
            .info(
                "[Recipe] selection.toggle id=\(id, privacy: .private) selected=\(self.selectedIds.contains(id), privacy: .public) count=\(self.selectedIds.count, privacy: .public)"
            )
    }

    func clearQuery() {
        query = ""
    }

    func available(history: [Ingredient], draftRows: [RecipeDraftViewModel.Row]) -> [Ingredient] {
        history.filter { ingredient in
            !draftRows.contains { $0.identity.matches(ingredient.identity) }
        }
    }

    func filtered(history: [Ingredient], draftRows: [RecipeDraftViewModel.Row]) -> [Ingredient] {
        let visible = available(history: history, draftRows: draftRows)
        let normalizedQuery = IngredientIdentity.normalized(query)
        guard !normalizedQuery.isEmpty else { return visible }
        return visible.filter { ingredient in
            IngredientIdentity.normalized(ingredient.name).contains(normalizedQuery)
                || IngredientIdentity.normalized(ingredient.brand ?? "").contains(normalizedQuery)
        }
    }

    func selectedIngredients(history: [Ingredient], draftRows: [RecipeDraftViewModel.Row]) -> [Ingredient] {
        available(history: history, draftRows: draftRows).filter { ingredient in
            ingredient.id.map(selectedIds.contains) ?? false
        }
    }
}
