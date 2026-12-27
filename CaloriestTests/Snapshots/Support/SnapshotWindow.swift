import SwiftUI
import UIKit

struct SnapshotWindow {

    struct KeepsChanging: Error, CustomStringConvertible {
        let description: String
    }

    private static let frameInterval: Duration = .milliseconds(100)
    private static let restingTime: Duration = .milliseconds(500)
    private static let restingFrames = 5
    private static let limit: Duration = .seconds(5)
    private static let fewestFramesToGiveUp = 25

    private let window: UIWindow
    private let size: CGSize
    private let format = UIGraphicsImageRendererFormat()

    init(_ controller: UIViewController, on scene: UIWindowScene, scale: CGFloat) {
        window = UIWindow(windowScene: scene)
        window.rootViewController = controller
        size = window.bounds.size
        format.scale = scale
        format.preferredRange = .standard
        format.opaque = true
    }

    func show() {
        window.makeKeyAndVisible()
    }

    func perform(_ steps: (UIWindow) async throws -> Void) async rethrows {
        try await steps(window)
    }

    func close() {
        window.rootViewController?.dismiss(animated: false)
        window.rootViewController = nil
        window.isHidden = true
        window.windowScene = nil
    }

    func picture(in style: UIUserInterfaceStyle) async throws -> UIImage {
        window.overrideUserInterfaceStyle = style
        let clock = ContinuousClock()
        let start = clock.now
        var resting = frame()
        var restingSince = clock.now
        var equalFrames = 1
        var frames = 1
        while clock.now - start < Self.limit || frames < Self.fewestFramesToGiveUp {
            try await Task.sleep(for: Self.frameInterval)
            let next = frame()
            frames += 1
            if Self.pixels(next) == Self.pixels(resting) {
                equalFrames += 1
            } else {
                resting = next
                restingSince = clock.now
                equalFrames = 1
            }
            if equalFrames >= Self.restingFrames, clock.now - restingSince >= Self.restingTime {
                return resting
            }
        }
        let seconds = Duration.UnitsFormatStyle.units(allowed: [.seconds], width: .narrow, fractionalPart: .show(length: 1))
        throw KeepsChanging(
            description: "the screen keeps changing: \(frames) frames in \((clock.now - start).formatted(seconds)), "
                + "the last change after \((restingSince - start).formatted(seconds))"
        )
    }

    private func frame() -> UIImage {
        UIGraphicsImageRenderer(size: size, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
    }

    private static func pixels(_ image: UIImage) -> CFData? {
        image.cgImage?.dataProvider?.data
    }
}
