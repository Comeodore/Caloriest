import AVFoundation
import XCTest
@testable import Caloriest

@MainActor
final class ScannerCameraAccessTests: BaseTestCase {

    private let camera = MockScannerCamera()

    private func makeEngine() -> BarcodeScanEngine<String> {
        BarcodeScanEngine(camera: camera)
    }

    private func name(_ stage: BarcodeScanEngine<String>.Stage) -> String {
        String(describing: stage)
    }

    func test_deniedCamera_leadsToSettings_althoughTheScannerReportsUnavailable() async {
        camera.authorization = .denied
        camera.isAvailable = false
        let engine = makeEngine()

        await engine.start()

        XCTAssertEqual(name(engine.stage), "denied")
    }

    func test_refusingTheQuestion_leadsToSettings() async {
        camera.authorization = .notDetermined
        camera.grantsAccess = false
        let engine = makeEngine()

        await engine.start()

        XCTAssertEqual(name(engine.stage), "denied")
        XCTAssertEqual(camera.requestCount, 1)
    }

    func test_accessTurnedOnInSettings_startsScanning() async {
        camera.authorization = .denied
        let engine = makeEngine()
        await engine.start()

        camera.authorization = .authorized
        await engine.recheckPermissionFromForeground()

        XCTAssertEqual(name(engine.stage), "scanning")
    }

    func test_phoneWithoutAScanner_isNotAskedForTheCamera() async {
        camera.isSupported = false
        camera.authorization = .notDetermined
        let engine = makeEngine()

        await engine.start()

        XCTAssertEqual(name(engine.stage), "unsupported")
        XCTAssertEqual(camera.requestCount, 0)
    }

    func test_cameraThatStops_isReported_andTryAgainStartsIt() async {
        let engine = makeEngine()
        await engine.start()

        engine.cameraFailed()
        guard case .error = engine.stage else { return XCTFail("stage is \(engine.stage)") }

        await engine.retry()
        XCTAssertEqual(name(engine.stage), "scanning")
    }
}
