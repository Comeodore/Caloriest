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

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Scan")

    var stage: Stage = .checkingPermission

    private let foodRepository: FoodRepositoryProtocol
    private let client: OpenFoodFactsClientProtocol
    private let uid: String
    private var lastHandled: String?
    private(set) var lookupTask: Task<Void, Never>?

    init(
        uid: String,
        foodRepository: FoodRepositoryProtocol = FoodRepository(),
        client: OpenFoodFactsClientProtocol = OpenFoodFactsClient()
    ) {
        self.uid = uid
        self.foodRepository = foodRepository
        self.client = client
        Self.logger.info("[Scan] ScanViewModel.init uid=\(uid, privacy: .private)")
    }

    @MainActor
    func start() async {
        Self.logger.info("[Scan] start")
        guard scannerHardwareAvailable() else {
            transition(to: .unsupported)
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            transition(to: .scanning)
        case .notDetermined:
            Self.logger.info("[Scan] requesting camera permission")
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
        Self.logger.info("[Scan] tearDown")
        lookupTask?.cancel()
        lookupTask = nil
        lastHandled = nil
    }

    @MainActor
    func handleBarcode(_ barcode: String) {
        guard barcode != lastHandled else { return }
        guard !isLookupActive else { return }
        Self.logger.info("[Scan] barcode detected: \(barcode, privacy: .public)")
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
        Self.logger.info("[Scan] cancelDetected → back to scanning")
        lastHandled = nil
        transition(to: .scanning)
    }

    @MainActor
    func resumeScanning() async {
        Self.logger.info("[Scan] resumeScanning → re-evaluate scanner")
        lastHandled = nil
        await start()
    }

    @MainActor
    func recheckPermissionFromForeground() async {
        guard case .denied = stage else { return }
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        guard status == .authorized else { return }
        Self.logger.info("[Scan] permission granted from Settings → resume scanning")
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
                Self.logger.info("[Scan] local hit foodId=\(foodId, privacy: .private)")
                let selected = SelectedFood(
                    name: existing.name,
                    brand: existing.brand,
                    per100g: existing.per100g,
                    defaultServingG: existing.defaultServingG,
                    provenance: .ownLibrary(foodId: foodId)
                )
                transition(to: .detected(selected))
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
            let response = try await client.product(barcode: barcode)
            try Task.checkCancellation()
            guard response.status == 1, let product = response.product else {
                transition(to: .notFound(barcode: barcode))
                return
            }
            guard let selected = OFFProduct.toSelectedFood(barcode: barcode, product: product) else {
                Self.logger.warning("[Scan] OFF hit rejected (no kcal data) barcode=\(barcode, privacy: .public)")
                transition(to: .error(message: OFFError.noKcalData.errorDescription ?? "No kcal data"))
                return
            }
            transition(to: .detected(selected))
        } catch is CancellationError {
            return
        } catch let off as OFFError {
            switch off {
            case let .notFound(barcode):
                transition(to: .notFound(barcode: barcode))
            default:
                Self.logger.warning("[Scan] OFF lookup OFFError: \(String(describing: off), privacy: .public)")
                transition(to: .error(message: off.errorDescription ?? "Couldn't reach Open Food Facts"))
            }
        } catch {
            Self.logger.error("[Scan] OFF lookup transport error: \(error.localizedDescription, privacy: .public)")
            transition(to: .error(message: error.localizedDescription))
        }
    }

    @MainActor
    private func transition(to next: Stage) {
        Self.logger.info("[Scan] stage → \(String(describing: next), privacy: .public)")
        stage = next
    }
}
