import AVFoundation
import Foundation

protocol BarcodeScanLookupRunner: AnyObject {
    func runLookup(barcode: String) async
}

@Observable
final nonisolated class BarcodeScanEngine<Detected> {

    enum Stage {
        case checkingPermission
        case denied
        case unsupported
        case scanning
        case looking(barcode: String)
        case detected(Detected)
        case incomplete(ProductPrefill)
        case notFound(barcode: String)
        case error(message: String)
    }

    var stage: Stage = .checkingPermission

    private(set) var barcode: String?
    private(set) var lookupTask: Task<Void, Never>?
    @ObservationIgnored weak var delegate: (any BarcodeScanLookupRunner)?

    private let camera: ScannerCamera

    init(camera: ScannerCamera = SystemScannerCamera()) {
        self.camera = camera
    }

    @MainActor
    func start() async {
        guard camera.isSupported else {
            transition(to: .unsupported)
            return
        }
        guard await hasCameraAccess() else {
            transition(to: .denied)
            return
        }
        transition(to: camera.isAvailable ? .scanning : .unsupported)
    }

    @MainActor
    func tearDown() async {
        lookupTask?.cancel()
        lookupTask = nil
        barcode = nil
    }

    @MainActor
    func handleBarcode(_ scanned: String) {
        let code = BarcodeFormat.gtin14(scanned)
        guard case .scanning = stage, code != barcode else { return }
        beginLookup(code)
    }

    @MainActor
    func resumeScanning() async {
        barcode = nil
        await start()
    }

    @MainActor
    func retry() async {
        guard let barcode else {
            await start()
            return
        }
        beginLookup(barcode)
    }

    @MainActor
    func cameraFailed() {
        switch stage {
        case .scanning, .looking:
            lookupTask?.cancel()
            transition(to: .error(message: String(localized: "The camera stopped working. Try again.")))
        default:
            break
        }
    }

    @MainActor
    func recheckPermissionFromForeground() async {
        guard case .denied = stage, camera.authorization == .authorized else { return }
        await start()
    }

    @MainActor
    func transition(to next: Stage) {
        stage = next
    }

    private func hasCameraAccess() async -> Bool {
        switch camera.authorization {
        case .authorized: true
        case .notDetermined: await camera.requestAccess()
        default: false
        }
    }

    @MainActor
    private func beginLookup(_ code: String) {
        barcode = code
        transition(to: .looking(barcode: code))
        lookupTask = Task { @MainActor [weak self] in
            await self?.delegate?.runLookup(barcode: code)
        }
    }
}
