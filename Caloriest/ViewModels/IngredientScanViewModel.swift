import Foundation
import OSLog

@Observable
final nonisolated class IngredientScanViewModel: BarcodeScanLookupRunner {

    private static let logger: Logger = .caloriest(.ingredients)

    let engine: BarcodeScanEngine<Ingredient>

    private let ingredientRepository: IngredientRepositoryProtocol
    private let client: FoodSearchClientProtocol
    private let imageWarmer: FoodImageWarming
    private let ownProducts: OwnProducts
    private let uid: String

    init(
        uid: String,
        ownProducts: OwnProducts,
        ingredientRepository: IngredientRepositoryProtocol = RepositoryFactory.ingredientRepository(),
        client: FoodSearchClientProtocol = RepositoryFactory.foodSearchClient(),
        imageWarmer: FoodImageWarming = FoodImageWarmer(),
        camera: ScannerCamera = SystemScannerCamera()
    ) {
        self.uid = uid
        self.ownProducts = ownProducts
        self.ingredientRepository = ingredientRepository
        self.client = client
        self.imageWarmer = imageWarmer
        self.engine = BarcodeScanEngine(camera: camera)
        self.engine.delegate = self
    }

    @MainActor
    func runLookup(barcode: String) async {
        if let own = ownProducts.match(barcode: barcode, slug: "") {
            await presentDetected(Ingredient(food: own))
            return
        }
        do {
            if let existing = try await ingredientRepository.findByBarcode(barcode, uid: uid) {
                await presentDetected(existing)
                return
            }
        } catch is CancellationError {
            return
        } catch {
            Self.logger.error("[Ingredients] scan findByBarcode failed: \(error.localizedDescription, privacy: .public)")
            engine.transition(to: .error(message: String(localized: "Couldn't read your products. Try again.")))
            return
        }

        do {
            let product = try await client.barcode(barcode)
            try Task.checkCancellation()
            switch ProductLookup(product, scanned: barcode, as: { Self.makeIngredient(barcode: barcode, product: $0) }) {
            case let .found(ingredient):
                await presentDetected(ingredient)
            case let .incomplete(prefill):
                engine.transition(to: .incomplete(prefill))
            case .shopSilent:
                engine.transition(to: .error(message: ShopSilence.lookupMessage))
            case .notFound:
                engine.transition(to: .notFound(barcode: barcode))
            }
        } catch is CancellationError {
            return
        } catch {
            let failure = ProxyError(error)
            Self.logger.warning("[Ingredients] scan proxy lookup failed: \(String(describing: failure), privacy: .public)")
            engine.transition(to: .error(message: failure.message))
        }
    }

    private nonisolated static func makeIngredient(barcode: String, product: FoodProduct) -> Ingredient? {
        var ingredient = NewIngredientSearchViewModel.makeIngredient(
            product: product,
            fallbackName: String(localized: "Untitled product"),
            fallbackIsLiquid: nil
        )
        if ingredient?.barcode?.trimmedNonEmpty == nil {
            ingredient?.barcode = barcode
        }
        return ingredient
    }

    @MainActor
    private func presentDetected(_ ingredient: Ingredient) async {
        await imageWarmer.warm(imageURL: ingredient.imageURL)
        guard !Task.isCancelled else { return }
        engine.transition(to: .detected(ingredient))
    }
}
