import Foundation

nonisolated enum DiaryFoodResolver {

    enum Outcome {
        case resolved(Food?)
        case failed
    }

    enum Resolution {
        case unresolved
        case resolved(Food?)

        var food: Food? {
            guard case let .resolved(food) = self else { return nil }
            return food
        }
    }

    static func resolve(foodIdPath: String?, uid: String) async -> Outcome {
        guard let foodIdPath, !foodIdPath.isEmpty else { return .resolved(nil) }
        do {
            let food = try await RepositoryFactory.foodRepository().fetchFood(foodIdPath: foodIdPath, uid: uid)
            return .resolved(food)
        } catch {
            return .failed
        }
    }
}
