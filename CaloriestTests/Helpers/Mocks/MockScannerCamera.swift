import AVFoundation
@testable import Caloriest

final nonisolated class MockScannerCamera: ScannerCamera {

    var isSupported = true
    var isAvailable = true
    var authorization: AVAuthorizationStatus = .authorized
    var grantsAccess = true
    private(set) var requestCount = 0

    func requestAccess() async -> Bool {
        requestCount += 1
        authorization = grantsAccess ? .authorized : .denied
        return grantsAccess
    }
}
