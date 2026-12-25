import OSLog
import SwiftUI
import Vision
import VisionKit

struct BarcodeScannerView: UIViewControllerRepresentable {

    let isScanning: Bool
    let onBarcode: @MainActor @Sendable (String) -> Void
    let onScannerFailure: @MainActor @Sendable () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onBarcode: onBarcode, onScannerFailure: onScannerFailure)
    }

    func makeUIViewController(context: Context) -> ScannerHostViewController {
        let host = ScannerHostViewController()
        host.coordinator = context.coordinator
        return host
    }

    func updateUIViewController(_ host: ScannerHostViewController, context: Context) {
        host.coordinator = context.coordinator
        context.coordinator.setScanning(isScanning)
    }

    static func dismantleUIViewController(_ host: ScannerHostViewController, coordinator: Coordinator) {
        host.tearDown()
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {

        private static let logger: Logger = .caloriest(.scan)

        let onBarcode: @MainActor @Sendable (String) -> Void
        let onScannerFailure: @MainActor @Sendable () -> Void

        private var isScanning = true
        private var barcodeInView: String?
        private var reportedBarcode: String?

        init(
            onBarcode: @escaping @MainActor @Sendable (String) -> Void,
            onScannerFailure: @escaping @MainActor @Sendable () -> Void
        ) {
            self.onBarcode = onBarcode
            self.onScannerFailure = onScannerFailure
        }

        func setScanning(_ scanning: Bool) {
            guard scanning != isScanning else { return }
            isScanning = scanning
            if let barcodeInView, barcodeInView != reportedBarcode {
                report(barcodeInView)
            }
        }

        func dataScanner(
            _ dataScanner: DataScannerViewController,
            didAdd addedItems: [RecognizedItem],
            allItems: [RecognizedItem]
        ) {
            guard let payload = Self.payload(in: addedItems) else { return }
            barcodeInView = payload
            report(payload)
        }

        func dataScanner(
            _ dataScanner: DataScannerViewController,
            didRemove removedItems: [RecognizedItem],
            allItems: [RecognizedItem]
        ) {
            barcodeInView = Self.payload(in: allItems)
        }

        func dataScanner(
            _ dataScanner: DataScannerViewController,
            becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable
        ) {
            Self.logger.error("[Scan] coordinator.becameUnavailable: \(String(describing: error), privacy: .public)")
            onScannerFailure()
        }

        private func report(_ payload: String) {
            guard isScanning else { return }
            reportedBarcode = payload
            Task { @MainActor in
                self.onBarcode(payload)
            }
        }

        private static func payload(in items: [RecognizedItem]) -> String? {
            for item in items {
                if case let .barcode(barcode) = item, let payload = barcode.payloadStringValue { return payload }
            }
            return nil
        }
    }
}

final class ScannerHostViewController: UIViewController {

    private static let logger: Logger = .caloriest(.scan)

    var coordinator: BarcodeScannerView.Coordinator?
    private var scannerController: DataScannerViewController?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
    }

    override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)
        guard scannerController == nil, Self.canScan else { return }
        do {
            try attachScanner()
        } catch {
            Self.logger.info("[Scan] early start failed, trying again on screen: \(error.localizedDescription, privacy: .public)")
            tearDown()
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard scannerController == nil else { return }
        guard Self.canScan else {
            Self.logger.warning("[Scan] DataScannerViewController unsupported/unavailable on this device")
            #if DEBUG
            reportDemoBarcode()
            #endif
            return
        }
        do {
            try attachScanner()
        } catch {
            Self.logger.error("[Scan] startScanning failed: \(error.localizedDescription, privacy: .public)")
            coordinator?.onScannerFailure()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        tearDown()
    }

    private static var canScan: Bool {
        DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }

    private func attachScanner() throws {
        let controller = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce, .code128])],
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

        try controller.startScanning()
    }

    #if DEBUG
    private func reportDemoBarcode() {
        guard let barcode = DemoMode.barcode else { return }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.2))
            self?.coordinator?.onBarcode(barcode)
        }
    }
    #endif

    func tearDown() {
        guard let controller = scannerController else { return }
        controller.stopScanning()
        controller.willMove(toParent: nil)
        controller.view.removeFromSuperview()
        controller.removeFromParent()
        scannerController = nil
    }
}
