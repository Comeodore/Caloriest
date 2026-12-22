import Foundation
import Observation

@Observable
final nonisolated class RecipeDiaryAdder {

    private(set) var isAdding = false
    private(set) var addedMeal: Meal?
    var failure: String?

    private let foodRepository: FoodRepositoryProtocol
    private var confirmationTask: Task<Void, Never>?

    init(foodRepository: FoodRepositoryProtocol = RepositoryFactory.foodRepository()) {
        self.foodRepository = foodRepository
    }

    var isIdle: Bool {
        !isAdding && addedMeal == nil
    }

    @MainActor
    func addWholeRecipe(_ dish: Dish, to meal: Meal, on day: CalendarDay, uid: String) async {
        guard isIdle else { return }
        isAdding = true
        defer { isAdding = false }
        let commit = CartCommitViewModel(
            items: [.recipe(dish)],
            meal: meal,
            day: day,
            foodRepository: foodRepository
        )
        if await commit.commit(uid: uid) {
            confirm(meal)
        } else {
            failure = commit.commitError?.errorDescription ?? String(localized: "Try again.")
        }
    }

    @MainActor
    func confirm(_ meal: Meal) {
        addedMeal = meal
        confirmationTask?.cancel()
        confirmationTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.5))
            if Task.isCancelled { return }
            self.addedMeal = nil
        }
    }
}
