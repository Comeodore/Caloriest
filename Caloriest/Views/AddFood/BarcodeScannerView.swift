import OSLog
import SwiftUI
import Vision
import VisionKit

struct BarcodeScannerView: UIViewControllerRepresentable {

    let onBarcode: @MainActor @Sendable (String) -> Void
    let onScannerError: @MainActor @Sendable (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onBarcode: onBarcode, onScannerError: onScannerError)
    }

    func makeUIViewController(context: Context) -> ScannerHostViewController {
        let host = ScannerHostViewController()
        host.coordinator = context.coordinator
        return host
    }

    func updateUIViewController(_ host: ScannerHostViewController, context: Context) {
        host.coordinator = context.coordinator
    }

    static func dismantleUIViewController(_ host: ScannerHostViewController, coordinator: Coordinator) {
        host.tearDown()
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {

        private static let logger = Logger(subsystem: "com.caloriest.app", category: "Scan")

        let onBarcode: @MainActor @Sendable (String) -> Void
        let onScannerError: @MainActor @Sendable (String) -> Void

        init(
            onBarcode: @escaping @MainActor @Sendable (String) -> Void,
            onScannerError: @escaping @MainActor @Sendable (String) -> Void
        ) {
            self.onBarcode = onBarcode
            self.onScannerError = onScannerError
        }

        func dataScanner(
            _ dataScanner: DataScannerViewController,
            didAdd addedItems: [RecognizedItem],
            allItems: [RecognizedItem]
        ) {
            for item in addedItems {
                guard case let .barcode(barcode) = item else { continue }
                guard let payload = barcode.payloadStringValue else { continue }
                Self.logger.info("[Scan] coordinator.didAdd payload=\(payload, privacy: .public)")
                Task { @MainActor in
                    self.onBarcode(payload)
                }
                return
            }
        }

        func dataScanner(
            _ dataScanner: DataScannerViewController,
            becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable
        ) {
            Self.logger.error("[Scan] coordinator.becameUnavailable: \(String(describing: error), privacy: .public)")
            Task { @MainActor in
                self.onScannerError(String(describing: error))
            }
        }
    }
}

final class ScannerHostViewController: UIViewController {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Scan")

    var coordinator: BarcodeScannerView.Coordinator?
    private var scannerController: DataScannerViewController?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard scannerController == nil else { return }
        attachScanner()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        tearDown()
    }

    private func attachScanner() {
        guard DataScannerViewController.isSupported, DataScannerViewController.isAvailable else {
            Self.logger.warning("[Scan] DataScannerViewController unsupported/unavailable on this device")
            return
        }
        let controller = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce, .code128, .qr])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isPinchToZoomEnabled: true,
            isGuidanceEnabled: false,
            isHighlightingEnabled: false
        )
        controller.delegate = coordinator
        addChild(controller)
        controller.view.frame = view.bounds
        controller.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        controller.view.backgroundColor = .black
        view.addSubview(controller.view)
        controller.didMove(toParent: self)
        scannerController = controller

        do {
            try controller.startScanning()
            Self.logger.info("[Scan] DataScannerViewController started")
        } catch {
            Self.logger.error("[Scan] startScanning failed: \(error.localizedDescription, privacy: .public)")
            coordinator?.onScannerError(error.localizedDescription)
        }
    }

    func tearDown() {
        guard let controller = scannerController else { return }
        controller.stopScanning()
        controller.willMove(toParent: nil)
        controller.view.removeFromSuperview()
        controller.removeFromParent()
        scannerController = nil
        Self.logger.info("[Scan] DataScannerViewController torn down")
    }
}
