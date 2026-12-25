import CoreGraphics
import Foundation

nonisolated struct LaunchRingGeometry: Equatable {

    static let nominalSpace: CGFloat = 1024
    static let nominalRadius: CGFloat = 340
    static let nominalStroke: CGFloat = 120
    static let nominalCenter: CGFloat = 512
    static let dotRadiusFactor: CGFloat = 0.18
    static let defaultSweep: CGFloat = 0.64
    static let nudgeDegrees: Double = 2
    static let groupRotationDegrees: Double = -90
    static let mark = LaunchRingGeometry(size: 130)

    let size: CGFloat
    let sweep: CGFloat
    let radius1024: CGFloat
    let stroke1024: CGFloat

    init(
        size: CGFloat,
        sweep: CGFloat = LaunchRingGeometry.defaultSweep,
        radius1024: CGFloat = LaunchRingGeometry.nominalRadius,
        stroke1024: CGFloat = LaunchRingGeometry.nominalStroke
    ) {
        self.size = size
        self.sweep = sweep
        self.radius1024 = radius1024
        self.stroke1024 = stroke1024
    }

    var scale: CGFloat {
        size / LaunchRingGeometry.nominalSpace
    }

    var scaledRadius: CGFloat {
        radius1024 * scale
    }

    var scaledStroke: CGFloat {
        stroke1024 * scale
    }

    var trimEnd: CGFloat {
        sweep
    }

    var arcRotationDegrees: Double {
        LaunchRingGeometry.groupRotationDegrees + LaunchRingGeometry.nudgeDegrees
    }

    var scaledCenter: CGPoint {
        let c = LaunchRingGeometry.nominalCenter * scale
        return CGPoint(x: c, y: c)
    }

    var dotRadius: CGFloat {
        stroke1024 * LaunchRingGeometry.dotRadiusFactor * scale
    }

    var dotAngleRadians: CGFloat {
        (CGFloat(LaunchRingGeometry.nudgeDegrees) / 360 + sweep) * 2 * .pi - .pi / 2
    }

    var scaledDotPoint: CGPoint {
        let center = LaunchRingGeometry.nominalCenter * scale
        let r = scaledRadius
        let angle = dotAngleRadians
        return CGPoint(
            x: center + r * cos(angle),
            y: center + r * sin(angle)
        )
    }
}
