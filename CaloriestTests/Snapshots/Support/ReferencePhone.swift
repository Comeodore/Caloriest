import UIKit

enum ReferencePhone {

    private static let name = "iPhone 17e"
    private static let model = "iPhone18,5"
    private static let system = "27.2"
    private static let screen = CGSize(width: 390, height: 844)
    static let scale: CGFloat = 3

    struct Mismatch: Error, CustomStringConvertible {
        let description: String
    }

    static func check(_ scene: UIWindowScene) throws {
        let environment = ProcessInfo.processInfo.environment
        let device = UIDevice.current
        guard environment["SIMULATOR_MODEL_IDENTIFIER"] == model, device.systemVersion == system,
              scene.screen.bounds.size == screen, scene.screen.scale == scale else {
            let current = environment["SIMULATOR_DEVICE_NAME"] ?? device.model
            throw Mismatch(
                description: "Pictures are compared only on the reference phone, the \(name) simulator with iOS \(system), "
                    + "and this is \(current) with iOS \(device.systemVersion)."
            )
        }
    }
}
