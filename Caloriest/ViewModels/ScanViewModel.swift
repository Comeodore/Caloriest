import Foundation
import OSLog

@Observable
final nonisolated class ScanViewModel: BarcodeScanLookupRunner {

    typealias Stage = BarcodeScanEngine<SelectedFood>.Stage

    private static let logger: Logger = .caloriest(.scan)

    private let engine: BarcodeScanEngine<SelectedFood>
    private let foodRepository: FoodRepositoryProtocol
    private let client: FoodSearchClientProtocol
    private let imageWarmer: FoodImageWarming
    private let uid: String

    init(
        uid: String,
        foodRepository: FoodRepositoryProtocol = RepositoryFactory.foodRepository(),
        client: FoodSearchClientProtocol = RepositoryFactory.foodSearchClient(),
        imageWarmer: FoodImageWarming = FoodImageWarmer()
    ) {
        self.uid = uid
        self.foodRepository = foodRepository
        self.client = client
        self.imageWarmer = imageWarmer
        self.engine = BarcodeScanEngine(gate: .notWhileLooking)
        self.engine.delegate = self
    }

    private(set) var lastScannedBarcode: String?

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
    func cancelDetected() {
        engine.resetLastHandled()
        engine.transition(to: .scanning)
    }

    @MainActor
    func runLookup(barcode: String) async {
        lastScannedBarcode = barcode
        do {
            if let existing = try await foodRepository.findByBarcode(barcode, uid: uid) {
                guard let foodId = existing.id else {
                    Self.logger.fault("[Scan] findByBarcode hit without id barcode=\(barcode, privacy: .public)")
                    engine.transition(to: .error(message: "Couldn't read the saved food. Try again."))
                    return
                }
                let selected = SelectedFood(
                    ownLibrary: existing,
                    foodId: foodId,
                    defaultServingG: existing.defaultServingG
                )
                await presentDetected(selected)
                return
            }
        } catch is CancellationError {
            return
        } catch {
            Self.logger.error("[Scan] findByBarcode failed: \(error.localizedDescription, privacy: .public)")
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
            guard let selected = Self.makeSelectedFood(barcode: barcode, product: product) else {
                engine.transition(to: .notFound(barcode: barcode))
                return
            }
            await presentDetected(selected)
        } catch is CancellationError {
            return
        } catch let food as FoodSearchError {
            Self.logger.warning("[Scan] barcode lookup FoodSearchError: \(String(describing: food), privacy: .public)")
            engine.transition(to: .error(message: food.errorDescription ?? "Couldn't reach the food service"))
        } catch {
            Self.logger.error("[Scan] barcode lookup error: \(error.localizedDescription, privacy: .public)")
            engine.transition(to: .error(message: error.localizedDescription))
        }
    }

    nonisolated static func makeSelectedFood(barcode: String, product: FoodProduct) -> SelectedFood? {
        guard let source = product.source.flatMap(FoodSource.init(rawValue:)) else {
            logger
                .error(
                    "[Scan] makeSelectedFood dropped: unparseable source=\(product.source ?? "nil", privacy: .public) barcode=\(barcode, privacy: .public)"
                )
            return nil
        }
        guard let per100g = product.per100g.complete else {
            logger
                .warning(
                    "[Scan] makeSelectedFood dropped: incomplete per100g barcode=\(barcode, privacy: .public)"
                )
            return nil
        }
        return SelectedFood(
            remote: product,
            source: source,
            per100g: per100g,
            name: product.name ?? "Untitled product",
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
        let raw = selected.imageURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !raw.isEmpty, let url = URL(string: raw) {
            await imageWarmer.warm(urls: [url], deadline: 0.6)
        }
        guard !Task.isCancelled else { return }
        engine.transition(to: .detected(selected))
    }
}
