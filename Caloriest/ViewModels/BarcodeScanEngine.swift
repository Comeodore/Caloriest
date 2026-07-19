import AVFoundation
import Foundation
import VisionKit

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
        case notFound(barcode: String)
        case error(message: String)
    }

    enum LookupGate {
        case notWhileLooking
        case onlyWhileScanning
    }

    var stage: Stage = .checkingPermission

    private let gate: LookupGate
    private var lastHandled: String?
    private(set) var lookupTask: Task<Void, Never>?
    @ObservationIgnored weak var delegate: (any BarcodeScanLookupRunner)?

    init(gate: LookupGate) {
        self.gate = gate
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
        let code = BarcodeFormat.gtin14(barcode)
        guard code != lastHandled else { return }
        guard canBeginLookup else { return }
        beginLookup(code)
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
    func resetLastHandled() {
        lastHandled = nil
    }

    @MainActor
    func transition(to next: Stage) {
        stage = next
    }

    @MainActor
    private var canBeginLookup: Bool {
        switch gate {
        case .notWhileLooking:
            if case .looking = stage { return false }
            return true
        case .onlyWhileScanning:
            if case .scanning = stage { return true }
            return false
        }
    }

    @MainActor
    private func beginLookup(_ barcode: String) {
        lastHandled = barcode
        transition(to: .looking(barcode: barcode))
        lookupTask = Task { @MainActor [weak self] in
            await self?.delegate?.runLookup(barcode: barcode)
        }
    }

    @MainActor
    private func scannerHardwareAvailable() -> Bool {
        DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }
}
