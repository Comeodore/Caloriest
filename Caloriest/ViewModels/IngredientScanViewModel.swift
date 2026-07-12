import AVFoundation
import Foundation
import OSLog
import VisionKit

@Observable
final nonisolated class IngredientScanViewModel {

    enum Stage {
        case checkingPermission
        case denied
        case unsupported
        case scanning
        case looking(barcode: String)
        case detected(Ingredient)
        case notFound(barcode: String)
        case error(message: String)
    }

    private static let logger: Logger = .caloriest(.ingredients)

    var stage: Stage = .checkingPermission

    private let ingredientRepository: IngredientRepositoryProtocol
    private let client: FoodSearchClientProtocol
    private let uid: String
    private var lastHandled: String?
    private(set) var lookupTask: Task<Void, Never>?

    init(
        uid: String,
        ingredientRepository: IngredientRepositoryProtocol = RepositoryFactory.ingredientRepository(),
        client: FoodSearchClientProtocol = RepositoryFactory.foodSearchClient()
    ) {
        self.uid = uid
        self.ingredientRepository = ingredientRepository
        self.client = client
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
        guard case .scanning = stage else { return }
        beginLookup(barcode)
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
    private func beginLookup(_ barcode: String) {
        lastHandled = barcode
        transition(to: .looking(barcode: barcode))
        lookupTask = Task { @MainActor [weak self] in
            await self?.runLookup(barcode: barcode)
        }
    }

    @MainActor
    private func runLookup(barcode: String) async {
        do {
            if let existing = try await ingredientRepository.findByBarcode(barcode, uid: uid) {
                deliverPick(existing)
                return
            }
        } catch is CancellationError {
            return
        } catch {
            Self.logger.error("[Ingredients] scan findByBarcode failed: \(error.localizedDescription, privacy: .public)")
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
            guard var ingredient = NewIngredientSearchViewModel.makeIngredient(
                product: product,
                fallbackName: "Untitled ingredient",
                fallbackIsLiquid: nil
            ) else {
                transition(to: .notFound(barcode: barcode))
                return
            }
            if ingredient.barcode?.trimmedNonEmpty == nil {
                ingredient.barcode = barcode
            }
            deliverPick(ingredient)
        } catch is CancellationError {
            return
        } catch let food as FoodSearchError {
            Self.logger.warning("[Ingredients] scan proxy lookup FoodSearchError: \(String(describing: food), privacy: .public)")
            transition(to: .error(message: food.errorDescription ?? "Couldn't reach the food service"))
        } catch {
            Self.logger.error("[Ingredients] scan proxy lookup error: \(error.localizedDescription, privacy: .public)")
            transition(to: .error(message: error.localizedDescription))
        }
    }

    @MainActor
    private func deliverPick(_ ingredient: Ingredient) {
        transition(to: .detected(ingredient))
    }

    @MainActor
    private func scannerHardwareAvailable() -> Bool {
        DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }

    @MainActor
    private func transition(to next: Stage) {
        stage = next
    }
}
