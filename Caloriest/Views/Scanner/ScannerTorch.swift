import AVFoundation

enum ScannerTorch {

    static var isAvailable: Bool {
        #if DEBUG
        if DemoMode.isActive { return true }
        #endif
        return device != nil
    }

    static func set(_ on: Bool) -> Bool {
        #if DEBUG
        if DemoMode.isActive { return on }
        #endif
        guard let device, device.isTorchAvailable, (try? device.lockForConfiguration()) != nil else { return false }
        device.torchMode = on ? .on : .off
        device.unlockForConfiguration()
        return on
    }

    private static var device: AVCaptureDevice? {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return nil }
        return device
    }
}
