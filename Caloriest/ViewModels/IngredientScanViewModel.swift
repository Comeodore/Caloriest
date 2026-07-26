import Foundation
import OSLog

@Observable
final nonisolated class IngredientScanViewModel: BarcodeScanLookupRunner {

    typealias Stage = BarcodeScanEngine<Ingredient>.Stage

    private static let logger: Logger = .caloriest(.ingredients)

    private let engine: BarcodeScanEngine<Ingredient>
    private let ingredientRepository: IngredientRepositoryProtocol
    private let client: FoodSearchClientProtocol
    private let imageWarmer: FoodImageWarming
    private let uid: String

    init(
        uid: String,
        ingredientRepository: IngredientRepositoryProtocol = RepositoryFactory.ingredientRepository(),
        client: FoodSearchClientProtocol = RepositoryFactory.foodSearchClient(),
        imageWarmer: FoodImageWarming = FoodImageWarmer()
    ) {
        self.uid = uid
        self.ingredientRepository = ingredientRepository
        self.client = client
        self.imageWarmer = imageWarmer
        self.engine = BarcodeScanEngine(gate: .onlyWhileScanning)
        self.engine.delegate = self
    }

    var stage: Stage {
        get { engine.stage }
        set { engine.stage = newValue }
    }

    var lookupTask: Task<Void, Never>? {
        engine.lookupTask
    }

    @MainActor
    func start() async {
        await engine.start()
    }

    @MainActor
    func tearDown() async {
        await engine.tearDown()
    }

    @MainActor
    func handleBarcode(_ barcode: String) {
        engine.handleBarcode(barcode)
    }

    @MainActor
    func resumeScanning() async {
        await engine.resumeScanning()
    }

    @MainActor
    func recheckPermissionFromForeground() async {
        await engine.recheckPermissionFromForeground()
    }

    @MainActor
    func runLookup(barcode: String) async {
        do {
            if let existing = try await ingredientRepository.findByBarcode(barcode, uid: uid) {
                await deliverPick(existing)
                return
            }
        } catch is CancellationError {
            return
        } catch {
            Self.logger.error("[Ingredients] scan findByBarcode failed: \(error.localizedDescription, privacy: .public)")
            engine.transition(to: .error(message: error.localizedDescription))
            return
        }

        do {
            let product = try await client.barcode(barcode)
            try Task.checkCancellation()
            guard let product, product.found else {
                engine.transition(to: .notFound(barcode: barcode))
                return
            }
            guard var ingredient = NewIngredientSearchViewModel.makeIngredient(
                product: product,
                fallbackName: "Untitled ingredient",
                fallbackIsLiquid: nil
            ) else {
                engine.transition(to: .notFound(barcode: barcode))
                return
            }
            if ingredient.barcode?.trimmedNonEmpty == nil {
                ingredient.barcode = barcode
            }
            await deliverPick(ingredient)
        } catch is CancellationError {
            return
        } catch let food as FoodSearchError {
            Self.logger.warning("[Ingredients] scan proxy lookup FoodSearchError: \(String(describing: food), privacy: .public)")
            engine.transition(to: .error(message: food.errorDescription ?? "Couldn't reach the food service"))
        } catch {
            Self.logger.error("[Ingredients] scan proxy lookup error: \(error.localizedDescription, privacy: .public)")
            engine.transition(to: .error(message: error.localizedDescription))
        }
    }

    @MainActor
    private func deliverPick(_ ingredient: Ingredient) async {
        await imageWarmer.warm(imageURL: ingredient.imageURL)
        guard !Task.isCancelled else { return }
        engine.transition(to: .detected(ingredient))
    }
}
