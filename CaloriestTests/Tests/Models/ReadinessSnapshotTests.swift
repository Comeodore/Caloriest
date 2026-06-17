import XCTest
@testable import Caloriest

@MainActor
final class ReadinessSnapshotTests: BaseTestCase {

    func test_isReady_serverOrigin_emptyData_returnsTrue() {
        let snapshot = ReadinessSnapshot(isFromCache: false, isEmpty: true)
        XCTAssertTrue(
            snapshot.isReady,
            "Readiness contract: (!isFromCache || !isEmpty). Server origin (isFromCache=false) → !isFromCache=true → ready " +
                "regardless of isEmpty. A server response with no data is still authoritative. " +
                "Spec source: task contract truth-table row 1."
        )
    }

    func test_isReady_serverOrigin_nonEmptyData_returnsTrue() {
        let snapshot = ReadinessSnapshot(isFromCache: false, isEmpty: false)
        XCTAssertTrue(
            snapshot.isReady,
            "Readiness contract: (!isFromCache || !isEmpty). Server origin (isFromCache=false) AND non-empty → both terms " +
                "are true → ready. Spec source: task contract truth-table row 2."
        )
    }

    func test_isReady_cacheOrigin_nonEmptyData_returnsTrue() {
        let snapshot = ReadinessSnapshot(isFromCache: true, isEmpty: false)
        XCTAssertTrue(
            snapshot.isReady,
            "Readiness contract: (!isFromCache || !isEmpty). Cached origin but non-empty → !isEmpty=true → ready. " +
                "This is the warm-relaunch instant path: cache has content, no server roundtrip needed. " +
                "Spec source: task contract truth-table row 3 (warm relaunch = instant)."
        )
    }

    func test_isReady_cacheOrigin_emptyData_returnsFalse() {
        let snapshot = ReadinessSnapshot(isFromCache: true, isEmpty: true)
        XCTAssertFalse(
            snapshot.isReady,
            "Readiness contract: (!isFromCache || !isEmpty). Cached origin AND empty → !isFromCache=false, !isEmpty=false → " +
                "NOT ready. This is the cold-cache case the launch ring must wait through. " +
                "Spec source: task contract truth-table row 4 (cold-cache case)."
        )
    }
}
