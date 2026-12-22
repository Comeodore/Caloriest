import AVFoundation
import VisionKit

nonisolated protocol ScannerCamera {

    @MainActor var isSupported: Bool { get }
    @MainActor var isAvailable: Bool { get }
    var authorization: AVAuthorizationStatus { get }
    func requestAccess() async -> Bool
}

nonisolated struct SystemScannerCamera: ScannerCamera {

    @MainActor var isSupported: Bool {
        #if DEBUG
        if DemoMode.isActive { return true }
        #endif
        return DataScannerViewController.isSupported
    }

    @MainActor var isAvailable: Bool {
        #if DEBUG
        if DemoMode.isActive { return true }
        #endif
        return DataScannerViewController.isAvailable
    }

    var authorization: AVAuthorizationStatus {
        AVCaptureDevice.authorizationStatus(for: .video)
    }

    func requestAccess() async -> Bool {
        await AVCaptureDevice.requestAccess(for: .video)
    }
}
