import UIKit
import XCTest
@testable import Caloriest

final class LaunchRingGeometryTests: XCTestCase {

    func test_sharedMark_hasTheSizeOfTheLaunchPicture() throws {
        let picture = try XCTUnwrap(UIImage(named: "LaunchRingMark"))

        XCTAssertEqual(LaunchRingGeometry.mark, LaunchRingGeometry(size: 130))
        XCTAssertEqual(picture.size, CGSize(width: LaunchRingGeometry.mark.size, height: LaunchRingGeometry.mark.size))
    }

    func test_sharedMark_numbersTheLaunchPictureIsDrawnFrom() {
        let mark = LaunchRingGeometry.mark

        XCTAssertEqual(mark.scaledRadius, 43.1641, accuracy: 0.0001)
        XCTAssertEqual(mark.scaledStroke, 15.2344, accuracy: 0.0001)
        XCTAssertEqual(mark.dotRadius, 2.7422, accuracy: 0.0001)
        XCTAssertEqual(mark.trimEnd, 0.64, accuracy: 0.0001)
        XCTAssertEqual(mark.arcRotationDegrees, -88, accuracy: 0.0001)
        XCTAssertEqual(mark.scaledDotPoint.x, 30.8015, accuracy: 0.001, "the dot stands at 142.4 degrees")
        XCTAssertEqual(mark.scaledDotPoint.y, 91.3363, accuracy: 0.001)
    }
}
