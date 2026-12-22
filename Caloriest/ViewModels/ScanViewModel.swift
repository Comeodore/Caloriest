import Foundation
import OSLog

@Observable
final nonisolated class ScanViewModel: BarcodeScanLookupRunner {

    private static let logger: Logger = .caloriest(.scan)

    let engine: BarcodeScanEngine<SelectedFood>

    private let foodRepository: FoodRepositoryProtocol
    private let client: FoodSearchClientProtocol
    private let imageWarmer: FoodImageWarming
    private let uid: String

    init(
        uid: String,
        foodRepository: FoodRepositoryProtocol = RepositoryFactory.foodRepository(),
        client: FoodSearchClientProtocol = RepositoryFactory.foodSearchClient(),
        imageWarmer: FoodImageWarming = FoodImageWarmer(),
        camera: ScannerCamera = SystemScannerCamera()
    ) {
        self.uid = uid
        self.foodRepository = foodRepository
        self.client = client
        self.imageWarmer = imageWarmer
        self.engine = BarcodeScanEngine(camera: camera)
        self.engine.delegate = self
    }

    @MainActor
    func runLookup(barcode: String) async {
        do {
            if let existing = try await foodRepository.findByBarcode(barcode, uid: uid) {
                guard let foodId = existing.id else {
                    Self.logger.fault("[Scan] findByBarcode hit without id barcode=\(barcode, privacy: .private)")
                    engine.transition(to: .error(message: String(localized: "Couldn't read the saved product. Try again.")))
                    return
                }
                await presentDetected(
                    SelectedFood(ownLibrary: existing, foodId: foodId, defaultServingG: existing.defaultServingG)
                )
                return
            }
        } catch is CancellationError {
            return
        } catch {
            Self.logger.error("[Scan] findByBarcode failed: \(error.localizedDescription, privacy: .public)")
            engine.transition(to: .error(message: String(localized: "Couldn't read your products. Try again.")))
            return
        }

        do {
            let product = try await client.barcode(barcode)
            try Task.checkCancellation()
            switch ProductLookup(product, scanned: barcode, as: { Self.makeSelectedFood(barcode: barcode, product: $0) }) {
            case let .found(selected):
                await presentDetected(selected)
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
            Self.logger.warning("[Scan] barcode lookup failed: \(String(describing: failure), privacy: .public)")
            engine.transition(to: .error(message: failure.message))
        }
    }

    nonisolated static func makeSelectedFood(barcode: String, product: FoodProduct) -> SelectedFood? {
        guard let per100g = product.per100g.complete else { return nil }
        return SelectedFood(
            remote: product,
            source: FoodSource(wire: product.source),
            per100g: per100g,
            name: product.name ?? String(localized: "Untitled product"),
            brand: product.brand,
            defaultServingG: product.defaultServingG,
            servingName: nil,
            isLiquid: product.isLiquid ?? false,
            slug: product.slug ?? "",
            barcode: product.barcode ?? barcode
        )
    }

    @MainActor
    private func presentDetected(_ selected: SelectedFood) async {
        await imageWarmer.warm(imageURL: selected.imageURL)
        guard !Task.isCancelled else { return }
        engine.transition(to: .detected(selected))
    }
}
