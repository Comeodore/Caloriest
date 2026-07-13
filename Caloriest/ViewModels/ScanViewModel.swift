import AVFoundation
import Foundation
import OSLog
import VisionKit

@Observable
final nonisolated class ScanViewModel {

    enum Stage {
        case checkingPermission
        case denied
        case unsupported
        case scanning
        case looking(barcode: String)
        case detected(SelectedFood)
        case notFound(barcode: String)
        case error(message: String)
    }

    private static let logger: Logger = .caloriest(.scan)

    var stage: Stage = .checkingPermission

    private let foodRepository: FoodRepositoryProtocol
    private let client: FoodSearchClientProtocol
    private let imageWarmer: FoodImageWarming
    private let uid: String
    private var lastHandled: String?
    private(set) var lookupTask: Task<Void, Never>?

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
    }

    @MainActor
    func start() async {
        guard scannerHardwareAvailable() else {
            transition(to: .unsupported)
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            transition(to: .scanning)
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            transition(to: granted ? .scanning : .denied)
        case .denied, .restricted:
            transition(to: .denied)
        @unknown default:
            transition(to: .denied)
        }
    }

    @MainActor
    func tearDown() async {
        lookupTask?.cancel()
        lookupTask = nil
        lastHandled = nil
    }

    @MainActor
    func handleBarcode(_ barcode: String) {
        guard barcode != lastHandled else { return }
        guard !isLookupActive else { return }
        beginLookup(barcode)
    }

    @MainActor
    private func beginLookup(_ barcode: String) {
        lastHandled = barcode
        transition(to: .looking(barcode: barcode))
        lookupTask = Task { @MainActor [weak self] in
            await self?.runLookup(barcode: barcode)
        }
    }

    @MainActor
    func cancelDetected() {
        lastHandled = nil
        transition(to: .scanning)
    }

    @MainActor
    func resumeScanning() async {
        lastHandled = nil
        await start()
    }

    @MainActor
    func recheckPermissionFromForeground() async {
        guard case .denied = stage else { return }
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        guard status == .authorized else { return }
        transition(to: .scanning)
    }

    @MainActor
    private var isLookupActive: Bool {
        switch stage {
        case .looking:
            true
        default:
            false
        }
    }

    @MainActor
    private func scannerHardwareAvailable() -> Bool {
        DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }

    @MainActor
    private func runLookup(barcode: String) async {
        do {
            if let existing = try await foodRepository.findByBarcode(barcode, uid: uid) {
                guard let foodId = existing.id else {
                    Self.logger.fault("[Scan] findByBarcode hit without id barcode=\(barcode, privacy: .public)")
                    transition(to: .error(message: "Couldn't read the saved food. Try again."))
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
            transition(to: .error(message: error.localizedDescription))
            return
        }

        do {
            let product = try await client.barcode(barcode)
            try Task.checkCancellation()
            guard let product, product.found else {
                transition(to: .notFound(barcode: barcode))
                return
            }
            guard let selected = Self.makeSelectedFood(barcode: barcode, product: product) else {
                transition(to: .notFound(barcode: barcode))
                return
            }
            await presentDetected(selected)
        } catch is CancellationError {
            return
        } catch let food as FoodSearchError {
            Self.logger.warning("[Scan] barcode lookup FoodSearchError: \(String(describing: food), privacy: .public)")
            transition(to: .error(message: food.errorDescription ?? "Couldn't reach the food service"))
        } catch {
            Self.logger.error("[Scan] barcode lookup error: \(error.localizedDescription, privacy: .public)")
            transition(to: .error(message: error.localizedDescription))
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
        return SelectedFood(
            remote: product,
            source: source,
            name: product.name ?? "Untitled product",
            brand: product.brand,
            defaultServingG: nil,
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
        transition(to: .detected(selected))
    }

    @MainActor
    private func transition(to next: Stage) {
        stage = next
    }
}
