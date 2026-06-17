import Foundation
import OSLog

@Observable
final nonisolated class IngredientSelectionViewModel {

    private static let logger: Logger = .caloriest(.recipe)

    var query: String = ""
    private(set) var selectedKeys: Set<String> = []
    private(set) var sessionFound: [Ingredient] = []
    private(set) var lastFoundKey: String?
    private var seenSourceKeys: Set<String> = []

    init() {
        Self.logger.info("[Recipe] IngredientSelectionViewModel.init")
    }

    var hasSelection: Bool {
        !selectedKeys.isEmpty
    }

    func selectionKey(for ingredient: Ingredient) -> String {
        if let id = ingredient.id?.trimmedNonEmpty {
            return "id:\(id)"
        }
        return "identity:\(ingredient.identity.normalizedNameBrandKey)"
    }

    func isSelected(_ ingredient: Ingredient) -> Bool {
        selectedKeys.contains(selectionKey(for: ingredient))
    }

    func toggle(_ ingredient: Ingredient) {
        let key = selectionKey(for: ingredient)
        if selectedKeys.contains(key) {
            selectedKeys.remove(key)
        } else {
            selectedKeys.insert(key)
        }
        Self.logger
            .info(
                "[Recipe] selection.toggle key=\(key, privacy: .private) selected=\(self.selectedKeys.contains(key), privacy: .public) count=\(self.selectedKeys.count, privacy: .public)"
            )
    }

    func isSessionKnown(_ ingredient: Ingredient) -> Bool {
        seenSourceKeys.contains(selectionKey(for: ingredient))
    }

    func markSessionSeen(_ ingredients: [Ingredient]) {
        for ingredient in ingredients {
            seenSourceKeys.insert(selectionKey(for: ingredient))
        }
    }

    func ingestFound(_ ingredient: Ingredient, history: [Ingredient], draftRows: [RecipeDraftViewModel.Row]) {
        if draftRows.contains(where: { $0.identity.matches(ingredient.identity) }) {
            lastFoundKey = nil
            Self.logger
                .info("[Recipe] selection.ingestFound already in draft name=\(ingredient.name, privacy: .public)")
            return
        }
        let existingMatch = sessionFound.first { $0.identity.matches(ingredient.identity) }
            ?? history.first { $0.identity.matches(ingredient.identity) }
        if let existing = existingMatch {
            let existingKey = selectionKey(for: existing)
            selectedKeys.insert(existingKey)
            lastFoundKey = existingKey
            Self.logger
                .info("[Recipe] selection.ingestFound dedupe→existing name=\(ingredient.name, privacy: .public)")
            return
        }
        let key = selectionKey(for: ingredient)
        sessionFound.insert(ingredient, at: 0)
        selectedKeys.insert(key)
        lastFoundKey = key
        Self.logger
            .info(
                "[Recipe] selection.ingestFound new name=\(ingredient.name, privacy: .public) session=\(self.sessionFound.count, privacy: .public)"
            )
    }

    func consumeLastFoundKey() -> String? {
        defer { lastFoundKey = nil }
        return lastFoundKey
    }

    func clearQuery() {
        query = ""
    }

    func available(history: [Ingredient], draftRows: [RecipeDraftViewModel.Row]) -> [Ingredient] {
        var seen = Set<String>()
        var ordered: [Ingredient] = []
        for ingredient in sessionFound + history {
            guard !draftRows.contains(where: { $0.identity.matches(ingredient.identity) }) else { continue }
            let key = ingredient.identity.normalizedNameBrandKey
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            ordered.append(ingredient)
        }
        return ordered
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
        available(history: history, draftRows: draftRows).filter { isSelected($0) }
    }
}
