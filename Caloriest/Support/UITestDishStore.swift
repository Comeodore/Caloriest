import Foundation
import OSLog

@MainActor
final class UITestDishStore {

    static let shared = UITestDishStore()

    private static let logger: Logger = .caloriest(.appLifecycle)

    private var dishes: [Dish] = []
    private var seeded = false
    private var observers: [UUID: AsyncStream<[Dish]>.Continuation] = [:]

    private init() {}

    func reset() {
        dishes = []
        seeded = false
        for (_, continuation) in observers {
            continuation.finish()
        }
        observers = [:]
        Self.logger.info("[App] UITestDishStore.reset")
    }

    func seedFixtureIfNeeded() {
        guard UITestEnvironment.shouldSeedRecipesFixture, !seeded else { return }
        seeded = true
        dishes = UITestEnvironment.recipesFixture()
        Self.logger.info("[App] UITestDishStore.seed count=\(self.dishes.count, privacy: .public)")
        broadcast()
    }

    @discardableResult
    func upsert(_ dish: Dish) -> String {
        var copy = dish
        let dishId = dish.id ?? "uitest-dish-\(UUID().uuidString)"
        copy.id = dishId
        if let index = dishes.firstIndex(where: { $0.id == dishId }) {
            dishes[index] = copy
        } else {
            dishes.append(copy)
        }
        Self.logger
            .info("[App] UITestDishStore.upsert dishId=\(dishId, privacy: .private) total=\(self.dishes.count, privacy: .public)")
        broadcast()
        return dishId
    }

    func delete(dishId: String) {
        dishes.removeAll { $0.id == dishId }
        Self.logger
            .info("[App] UITestDishStore.delete dishId=\(dishId, privacy: .private) remaining=\(self.dishes.count, privacy: .public)")
        broadcast()
    }

    func stream() -> AsyncStream<[Dish]> {
        AsyncStream { continuation in
            let token = UUID()
            observers[token] = continuation
            continuation.yield(snapshot)
            continuation.onTermination = { [weak self] _ in
                Task { @MainActor in
                    self?.observers.removeValue(forKey: token)
                }
            }
        }
    }

    private var snapshot: [Dish] {
        dishes.sorted { $0.name < $1.name }
    }

    private func broadcast() {
        let snap = snapshot
        for (_, continuation) in observers {
            continuation.yield(snap)
        }
    }
}
