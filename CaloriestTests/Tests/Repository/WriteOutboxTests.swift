@preconcurrency import FirebaseFirestore
import os
import XCTest
@testable import Caloriest

@MainActor
final class WriteOutboxTests: BaseTestCase {

    private let refused = OSAllocatedUnfairLock<[WriteSubject]>(initialState: [])
    private let acknowledged = OSAllocatedUnfairLock(initialState: 0)

    private var outbox: WriteOutbox {
        WriteOutbox { [refused] subject in refused.withLock { $0.append(subject) } }
    }

    private func answer(_ code: FirestoreErrorCode.Code?, ignoring ignored: FirestoreErrorCode.Code? = nil) {
        let receipt = outbox.receipt(.diary, "test", ignoring: ignored) { [acknowledged] in
            acknowledged.withLock { $0 += 1 }
        }
        receipt(code.map { NSError(domain: FirestoreErrorDomain, code: $0.rawValue) })
    }

    func test_refusedWrite_isReported() {
        answer(.permissionDenied)
        answer(.invalidArgument)
        XCTAssertEqual(refused.withLock { $0 }, [.diary, .diary])
        XCTAssertEqual(acknowledged.withLock { $0 }, 0)
    }

    func test_acceptedWrite_isAcknowledged_andSaysNothing() {
        answer(nil)
        XCTAssertEqual(refused.withLock { $0 }, [])
        XCTAssertEqual(acknowledged.withLock { $0 }, 1)
    }

    func test_shutdown_andExpectedErrors_areNotReported() {
        answer(.cancelled)
        answer(.notFound, ignoring: .notFound)
        XCTAssertEqual(refused.withLock { $0 }, [])
        XCTAssertEqual(acknowledged.withLock { $0 }, 0)
    }

    func test_liveOutbox_reachesTheMessageOnScreen() async {
        let center = WriteFailureCenter.shared
        center.dismiss()
        WriteOutbox.live.receipt(.weight, "test")(
            NSError(domain: FirestoreErrorDomain, code: FirestoreErrorCode.permissionDenied.rawValue)
        )
        await pollUntil { center.current == .weight }
        center.dismiss()
        XCTAssertNil(center.current)
    }
}
