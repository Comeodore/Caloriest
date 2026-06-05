import CoreGraphics
import XCTest
@testable import Caloriest

final class LaunchRingGeometryTests: XCTestCase {

    func test_scaledStroke_at130_returnsStroke120Scaled() {
        let geometry = LaunchRingGeometry(size: 130)
        XCTAssertEqual(geometry.scaledStroke, 120 * (130.0 / 1024.0), accuracy: 0.0001,
                       "scaledStroke = nominal 120 × size/1024. Spec: SPEC.md:46 stroke width 120, scaled to 130pt.")
    }

    func test_scaledRadius_at130_returnsRadius340Scaled() {
        let geometry = LaunchRingGeometry(size: 130)
        XCTAssertEqual(geometry.scaledRadius, 340 * (130.0 / 1024.0), accuracy: 0.0001,
                       "scaledRadius = nominal 340 × size/1024. Spec: SPEC.md:46 radius 340.")
    }

    func test_trimEnd_default_returns0point64_perIconMark() {
        let geometry = LaunchRingGeometry(size: 130)
        XCTAssertEqual(geometry.trimEnd, 0.64, accuracy: 0.0001,
                       "trimEnd = sweep = 0.64. Spec: SPEC.md:50 sweep 0.64 of the circumference (matches the app-icon End-Dot mark).")
    }

    func test_dotRadius_at130_returnsStrokeTimes0point18Scaled() {
        let geometry = LaunchRingGeometry(size: 130)
        XCTAssertEqual(geometry.dotRadius, 120 * 0.18 * (130.0 / 1024.0), accuracy: 0.0001,
                       "dotRadius = stroke 120 × 0.18 × scale. Spec: SPEC.md:52 end-dot radius 120 × 0.18.")
    }

    func test_arcRotationDegrees_isMinus88_groupRotationPlusNudge() {
        let geometry = LaunchRingGeometry(size: 130)
        XCTAssertEqual(geometry.arcRotationDegrees, -88, accuracy: 0.0001,
                       "arcRotation = group −90° + nudge +2°. Spec: SPEC.md:48 group −90°, SPEC.md:56 arc nudged 2° clockwise.")
    }

    func test_dotAngleRadians_default_includesTwoDegreeNudge() {
        let geometry = LaunchRingGeometry(size: 130)
        let expected = (2.0 / 360.0 + 0.64) * 2 * Double.pi - Double.pi / 2
        XCTAssertEqual(Double(geometry.dotAngleRadians), expected, accuracy: 0.0001,
                       "θ = (2/360 + 0.64)·2π − π/2. Spec: SPEC.md:56 end-dot angle includes the same 2° nudge.")
    }

    func test_scaledDotPoint_at130_matchesSpecFormula() {
        let geometry = LaunchRingGeometry(size: 130)
        let scale = 130.0 / 1024.0
        let center = 512.0 * scale
        let r = 340.0 * scale
        let angle = (2.0 / 360.0 + 0.64) * 2 * Double.pi - Double.pi / 2
        XCTAssertEqual(Double(geometry.scaledDotPoint.x), center + r * cos(angle), accuracy: 0.0001,
                       "ex = (512 + 340·cos θ) × scale. Spec: SPEC.md:52,56.")
        XCTAssertEqual(Double(geometry.scaledDotPoint.y), center + r * sin(angle), accuracy: 0.0001,
                       "ey = (512 + 340·sin θ) × scale. Spec: SPEC.md:52,56.")
    }

    func test_scaledCenter_at130_returnsHalfSize() {
        let geometry = LaunchRingGeometry(size: 130)
        XCTAssertEqual(geometry.scaledCenter.x, 65, accuracy: 0.0001,
                       "center = 512 × scale = size/2 = 65. Spec: SPEC.md:46 center (512,512).")
        XCTAssertEqual(geometry.scaledCenter.y, 65, accuracy: 0.0001)
    }

    func test_trimEnd_sweepZero_returnsZero_boundary() {
        let geometry = LaunchRingGeometry(size: 130, sweep: 0)
        XCTAssertEqual(geometry.trimEnd, 0, accuracy: 0.0001,
                       "Boundary: sweep 0 → no visible arc.")
    }

    func test_dotAngle_sweepZero_returnsNudgedTop_boundary() {
        let geometry = LaunchRingGeometry(size: 130, sweep: 0)
        let expected = (2.0 / 360.0) * 2 * Double.pi - Double.pi / 2
        XCTAssertEqual(Double(geometry.dotAngleRadians), expected, accuracy: 0.0001,
                       "Boundary: sweep 0 → θ = (2/360)·2π − π/2, the 2° nudge past the top.")
    }

    func test_dotAngle_sweepOne_returnsNudgedFullTurn_boundary() {
        let geometry = LaunchRingGeometry(size: 130, sweep: 1)
        let expected = (2.0 / 360.0 + 1.0) * 2 * Double.pi - Double.pi / 2
        XCTAssertEqual(Double(geometry.dotAngleRadians), expected, accuracy: 0.0001,
                       "Boundary: sweep 1 → θ = (2/360 + 1)·2π − π/2, the dot returns to the nudged top.")
    }

    func test_scale_at1024_returnsOne_identityCase() {
        let geometry = LaunchRingGeometry(size: 1024)
        XCTAssertEqual(geometry.scale, 1.0, accuracy: 0.0001,
                       "At nominal 1024 the scale is identity; scaledRadius == 340, scaledStroke == 120.")
        XCTAssertEqual(geometry.scaledRadius, 340, accuracy: 0.0001)
        XCTAssertEqual(geometry.scaledStroke, 120, accuracy: 0.0001)
    }
}
