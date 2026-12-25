import Foundation

@Observable
final nonisolated class IngredientSelectionViewModel {

    var query: String = ""
    private(set) var selectedKeys: Set<String> = []
    private(set) var sessionFound: [Ingredient] = []
    private(set) var lastFoundKey: String?
    private var seenSourceKeys: Set<String> = []

    var hasSelection: Bool {
        !selectedKeys.isEmpty
    }

    func selectionKey(for ingredient: Ingredient) -> String {
        ingredient.selectionKey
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
            return
        }
        let existingMatch = sessionFound.first { $0.identity.matches(ingredient.identity) }
            ?? history.first { $0.identity.matches(ingredient.identity) }
        if let existing = existingMatch {
            let existingKey = selectionKey(for: existing)
            selectedKeys.insert(existingKey)
            lastFoundKey = existingKey
            return
        }
        let key = selectionKey(for: ingredient)
        sessionFound.insert(ingredient, at: 0)
        selectedKeys.insert(key)
        lastFoundKey = key
    }

    func consumeLastFoundKey() -> String? {
        defer { lastFoundKey = nil }
        return lastFoundKey
    }

    func clearQuery() {
        query = ""
    }

    func listing(history: [Ingredient], foods: [Food], draftRows: [RecipeDraftViewModel.Row]) -> Listing {
        let everything = everythingAvailable(history: history, foods: foods, draftRows: draftRows)
        let words = SearchQuery(query)
        guard !words.isEmpty else { return everything }
        return Listing(
            recent: everything.recent.filter { words.matches($0.name, $0.brand) },
            products: everything.products.filter { words.matches($0.name, $0.brand) },
            inRecipe: draftRows.filter { words.matches($0.name, $0.brand) },
            selected: everything.selected
        )
    }

    func selectedIngredients(
        history: [Ingredient],
        foods: [Food],
        draftRows: [RecipeDraftViewModel.Row]
    ) -> [Ingredient] {
        everythingAvailable(history: history, foods: foods, draftRows: draftRows).selected
    }

    private func everythingAvailable(
        history: [Ingredient],
        foods: [Food],
        draftRows: [RecipeDraftViewModel.Row]
    ) -> Listing {
        var known = KnownIdentities()
        for row in draftRows {
            known.insert(row.identity)
        }
        let recent = (sessionFound + history).filter { known.insert($0.identity) }
        let products = foods.map(Ingredient.init(food:)).filter { known.insert($0.identity) }
        return Listing(
            recent: recent,
            products: products,
            inRecipe: [],
            selected: hasSelection ? (recent + products).filter(isSelected) : []
        )
    }
}

extension IngredientSelectionViewModel {

    nonisolated struct Listing: Equatable {

        let recent: [Ingredient]
        let products: [Ingredient]
        let inRecipe: [RecipeDraftViewModel.Row]
        let selected: [Ingredient]

        var isEmpty: Bool {
            recent.isEmpty && products.isEmpty && inRecipe.isEmpty
        }
    }

    private nonisolated struct KnownIdentities {

        private var barcodes: Set<String> = []
        private var names: Set<String> = []

        @discardableResult
        mutating func insert(_ identity: IngredientIdentity) -> Bool {
            let isNewName = names.insert(identity.normalizedNameBrandKey).inserted
            guard let barcode = identity.barcode?.trimmedNonEmpty else { return isNewName }
            let isNewBarcode = barcodes.insert(barcode).inserted
            return isNewName && isNewBarcode
        }
    }
}
