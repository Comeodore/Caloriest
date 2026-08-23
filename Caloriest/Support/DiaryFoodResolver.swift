import Foundation

nonisolated enum DiaryFoodResolver {

    enum Outcome {
        case resolved(Food?)
        case failed
    }

    enum Resolution {
        case unresolved
        case resolved(foodIdPath: String?, food: Food?)

        var food: Food? {
            guard case let .resolved(_, food) = self else { return nil }
            return food
        }

        func isFresh(for foodIdPath: String?) -> Bool {
            guard case let .resolved(path, _) = self else { return false }
            return path == foodIdPath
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
