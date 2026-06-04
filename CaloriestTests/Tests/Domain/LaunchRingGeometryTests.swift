import CoreGraphics
import XCTest
@testable import Caloriest

final class LaunchRingGeometryTests: XCTestCase {

    func test_scaledStroke_at116_returns13point59_perReadmeScale() {
        let geometry = LaunchRingGeometry(size: 116)
        XCTAssertEqual(geometry.scaledStroke, 120 * (116.0 / 1024.0), accuracy: 0.0001,
                       "scaledStroke = nominal 120 × size/1024. Spec: README.md:48 stroke width 120, scaled to 116pt.")
    }

    func test_scaledRadius_at116_returnsRadius340Scaled() {
        let geometry = LaunchRingGeometry(size: 116)
        XCTAssertEqual(geometry.scaledRadius, 340 * (116.0 / 1024.0), accuracy: 0.0001,
                       "scaledRadius = nominal 340 × size/1024. Spec: README.md:48 radius 340.")
    }

    func test_trimEnd_default_returns0point72_perReadmeSweep() {
        let geometry = LaunchRingGeometry(size: 116)
        XCTAssertEqual(geometry.trimEnd, 0.72, accuracy: 0.0001,
                       "trimEnd = sweep = 0.72. Spec: README.md:52 arc sweep 0.72 of circumference.")
    }

    func test_dotRadius_at116_returnsStrokeTimes0point18Scaled() {
        let geometry = LaunchRingGeometry(size: 116)
        XCTAssertEqual(geometry.dotRadius, 120 * 0.18 * (116.0 / 1024.0), accuracy: 0.0001,
                       "dotRadius = stroke 120 × 0.18 × scale. Spec: README.md:53 end-dot radius 120 × 0.18.")
    }

    func test_dotAngleRadians_default_returnsSweepFullTurnMinusQuarter() {
        let geometry = LaunchRingGeometry(size: 116)
        let expected = 0.72 * 2 * CGFloat.pi - CGFloat.pi / 2
        XCTAssertEqual(geometry.dotAngleRadians, expected, accuracy: 0.0001,
                       "θ = 0.72·2π − π/2. Spec: README.md:54 end-dot angle.")
    }

    func test_scaledDotPoint_at116_matchesReadmeFormula() {
        let geometry = LaunchRingGeometry(size: 116)
        let scale = 116.0 / 1024.0
        let center = 512.0 * scale
        let r = 340.0 * scale
        let angle = 0.72 * 2 * Double.pi - Double.pi / 2
        let expectedX = center + r * cos(angle)
        let expectedY = center + r * sin(angle)
        XCTAssertEqual(geometry.scaledDotPoint.x, CGFloat(expectedX), accuracy: 0.0001,
                       "ex = (512 + 340·cosθ) × scale. Spec: README.md:54.")
        XCTAssertEqual(geometry.scaledDotPoint.y, CGFloat(expectedY), accuracy: 0.0001,
                       "ey = (512 + 340·sinθ) × scale. Spec: README.md:54.")
    }

    func test_scaledCenter_at116_returnsHalfSize() {
        let geometry = LaunchRingGeometry(size: 116)
        XCTAssertEqual(geometry.scaledCenter.x, 58, accuracy: 0.0001,
                       "center = 512 × scale = size/2 = 58. Spec: README.md:48 center (512,512).")
        XCTAssertEqual(geometry.scaledCenter.y, 58, accuracy: 0.0001)
    }

    func test_trimEnd_sweepZero_returnsZero_boundary() {
        let geometry = LaunchRingGeometry(size: 116, sweep: 0)
        XCTAssertEqual(geometry.trimEnd, 0, accuracy: 0.0001,
                       "Boundary: sweep 0 → no visible arc.")
    }

    func test_dotAngle_sweepZero_returnsTopOfCircle_boundary() {
        let geometry = LaunchRingGeometry(size: 116, sweep: 0)
        XCTAssertEqual(geometry.dotAngleRadians, -CGFloat.pi / 2, accuracy: 0.0001,
                       "Boundary: sweep 0 → θ = −π/2 (12 o'clock after the −90° group rotation).")
    }

    func test_dotAngle_sweepOne_returnsFullTurnTop_boundary() {
        let geometry = LaunchRingGeometry(size: 116, sweep: 1)
        let expected = 2 * CGFloat.pi - CGFloat.pi / 2
        XCTAssertEqual(geometry.dotAngleRadians, expected, accuracy: 0.0001,
                       "Boundary: sweep 1 → θ = 2π − π/2, the dot returns to the top.")
    }

    func test_scale_at1024_returnsOne_identityCase() {
        let geometry = LaunchRingGeometry(size: 1024)
        XCTAssertEqual(geometry.scale, 1.0, accuracy: 0.0001,
                       "At nominal 1024 the scale is identity; scaledRadius == 340, scaledStroke == 120.")
        XCTAssertEqual(geometry.scaledRadius, 340, accuracy: 0.0001)
        XCTAssertEqual(geometry.scaledStroke, 120, accuracy: 0.0001)
    }
}
