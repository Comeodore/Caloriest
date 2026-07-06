import Foundation
import OSLog

@MainActor
final class UITestIngredientStore {

    static let shared = UITestIngredientStore()

    private static let logger: Logger = .caloriest(.appLifecycle)

    private var ingredients: [Ingredient] = []
    private var seeded = false
    private var observers: [UUID: AsyncStream<[Ingredient]>.Continuation] = [:]

    private init() {}

    func reset() {
        ingredients = []
        seeded = false
        for (_, continuation) in observers {
            continuation.finish()
        }
        observers = [:]
        Self.logger.info("[App] UITestIngredientStore.reset")
    }

    func seedFixtureIfNeeded() {
        guard UITestEnvironment.shouldSeedIngredientHistoryFixture, !seeded else { return }
        seeded = true
        ingredients = UITestEnvironment.ingredientHistoryFixture()
        Self.logger.info("[App] UITestIngredientStore.seed count=\(self.ingredients.count, privacy: .public)")
        broadcast()
    }

    @discardableResult
    func upsert(_ ingredient: Ingredient) -> Ingredient {
        if let index = ingredients.firstIndex(where: { $0.identity.matches(ingredient.identity) }) {
            var merged = ingredients[index]
            merged.per100g = ingredient.per100g
            merged.emoji = ingredient.emoji ?? merged.emoji
            merged.isLiquid = ingredient.isLiquid ?? merged.isLiquid
            merged.barcode = merged.barcode ?? ingredient.barcode
            ingredients.remove(at: index)
            ingredients.insert(merged, at: 0)
            Self.logger.info("[App] UITestIngredientStore.upsert touch name=\(ingredient.name, privacy: .public)")
            broadcast()
            return merged
        }
        var created = ingredient
        created.id = "uitest-ing-\(UUID().uuidString)"
        ingredients.insert(created, at: 0)
        Self.logger.info("[App] UITestIngredientStore.upsert create name=\(ingredient.name, privacy: .public)")
        broadcast()
        return created
    }

    func upsert(from snapshots: [DishIngredient]) {
        var createdCount = 0
        for snapshot in snapshots where !ingredients.contains(where: { $0.identity.matches(snapshot.identity) }) {
            let historyDoc = Ingredient(
                id: "uitest-ing-\(UUID().uuidString)",
                name: snapshot.name,
                brand: snapshot.brand,
                barcode: nil,
                per100g: snapshot.per100g,
                isLiquid: snapshot.isLiquid,
                emoji: snapshot.emoji,
                imageURL: snapshot.imageURL,
                source: .zakaz,
                lastUsedAt: nil,
                createdAt: nil,
                updatedAt: nil
            )
            ingredients.insert(historyDoc, at: 0)
            createdCount += 1
        }
        Self.logger
            .info(
                "[App] UITestIngredientStore.upsert created=\(createdCount, privacy: .public) total=\(self.ingredients.count, privacy: .public)"
            )
        broadcast()
    }

    func find(barcode: String) -> Ingredient? {
        ingredients.first { $0.barcode == barcode }
    }

    func stream() -> AsyncStream<[Ingredient]> {
        AsyncStream { continuation in
            let token = UUID()
            observers[token] = continuation
            continuation.yield(ingredients)
            continuation.onTermination = { [weak self] _ in
                Task { @MainActor in
                    self?.observers.removeValue(forKey: token)
                }
            }
        }
    }

    private func broadcast() {
        let snap = ingredients
        for (_, continuation) in observers {
            continuation.yield(snap)
        }
    }
}
