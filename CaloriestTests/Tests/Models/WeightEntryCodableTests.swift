import CaloriestShared
@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class WeightEntryCodableTests: FirestoreTestCase {

    func test_weightEntry_roundTrip_preservesKg_perSchema6() throws {
        let original = WeightEntry.makeMock(kg: 78.0)
        let decoded = try firestoreRoundTrip(original, documentPath: "users/uid/weights/2026-06-07")
        XCTAssertEqual(
            decoded.kg, 78.0, accuracy: 0.001,
            "CLAUDE.md §6: weights/{YYYY-MM-DD} 'kg: number' must survive Firestore encode/decode round-trip. " +
                "Spec: CLAUDE.md §6 '/weights/{YYYY-MM-DD} { kg: number, updatedAt }'."
        )
    }

    func test_weightEntry_kg_withDecimalPrecision_roundTrips() throws {
        let original = WeightEntry.makeMock(kg: 72.35)
        let decoded = try firestoreRoundTrip(original, documentPath: "users/uid/weights/2026-06-07")
        XCTAssertEqual(
            decoded.kg, 72.35, accuracy: 0.001,
            "CLAUDE.md §6: kg allows sub-integer precision (Body step step 0.1). " +
                "72.35 must round-trip without truncation to an integer. " +
                "Spec: CLAUDE.md §5.3 Body step 'Weight 30–220 kg step 0.1'."
        )
    }

    func test_weightEntry_kg_isEncodedAsNumber_notString() throws {
        let original = WeightEntry.makeMock(kg: 80.0)
        let dict = try Firestore.Encoder().encode(original)
        let kgValue = try XCTUnwrap(
            dict["kg"],
            "CLAUDE.md §6: 'kg' key must be present in the encoded dictionary"
        )
        let isNumeric = kgValue is Double || kgValue is Int || kgValue is NSNumber
        XCTAssertTrue(
            isNumeric,
            "CLAUDE.md §6: kg is 'number' in the schema — must encode as a numeric type, not a String. " +
                "Got type \(type(of: kgValue)) for value \(kgValue)."
        )
    }

    func test_weightEntry_updatedAt_isNilAfterOfflineRoundTrip_serverTimestampBehaviour() throws {
        let original = WeightEntry.makeMock(kg: 70.0)
        let decoded = try firestoreRoundTrip(original, documentPath: "users/uid/weights/2026-06-07")
        XCTAssertNil(
            decoded.updatedAt,
            "CLAUDE.md §6: updatedAt uses @ServerTimestamp — the local-cache sentinel (Timestamp 0) " +
                "does not survive offline Firestore.Encoder/Decoder round-trip outside the SDK; " +
                "decoded value is nil. Tests must not assert on @ServerTimestamp fields after an offline round-trip. " +
                "Spec: caloriest-unit-tests §2.2 '@DocumentID and @ServerTimestamp property wrappers are nil " +
                "after a round-trip through Firestore.Encoder/Decoder outside the real SDK'."
        )
    }

    func test_weightEntry_id_isPopulatedFromDocumentPath_whenDecodedWithReference() throws {
        let original = WeightEntry.makeMock(kg: 65.0)
        let decoded = try firestoreRoundTrip(original, documentPath: "users/uid/weights/2026-06-07")
        XCTAssertEqual(
            decoded.id, "2026-06-07",
            "CLAUDE.md §6 / caloriest-firestore §1: @DocumentID is populated from the document reference " +
                "provided to Firestore.Decoder. The FirestoreTestCase.firestoreRoundTrip helper passes " +
                "testFirestore.document(documentPath) as the document reference, so the decoder injects " +
                "the last path segment ('2026-06-07') into the @DocumentID field. " +
                "Spec: caloriest-firestore §1 '@DocumentID populates the id on reads'."
        )
    }

    func test_weightEntry_decode_fromExplicitDict_preservesKg_perSchema6() throws {
        let dict: [String: Any] = [
            "kg": 83.5,
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dict, as: WeightEntry.self,
                                              documentPath: "users/uid/weights/2026-06-07")
        XCTAssertEqual(
            decoded.kg, 83.5, accuracy: 0.001,
            "CLAUDE.md §6: decoding a Firestore-shaped [String: Any] for weights/{date} must preserve kg. " +
                "Spec: CLAUDE.md §6 weights schema."
        )
    }

    func test_weightEntry_kg_minimumBound_30kg_roundTrips() throws {
        let original = WeightEntry.makeMock(kg: 30.0)
        let decoded = try firestoreRoundTrip(original, documentPath: "users/uid/weights/2026-06-07")
        XCTAssertEqual(
            decoded.kg, 30.0, accuracy: 0.001,
            "CLAUDE.md §5.3 Body step lower bound: 'Weight 30–220 kg'. " +
                "The 30.0 boundary value must encode and decode without loss."
        )
    }

    func test_weightEntry_kg_maximumBound_220kg_roundTrips() throws {
        let original = WeightEntry.makeMock(kg: 220.0)
        let decoded = try firestoreRoundTrip(original, documentPath: "users/uid/weights/2026-06-07")
        XCTAssertEqual(
            decoded.kg, 220.0, accuracy: 0.001,
            "CLAUDE.md §5.3 Body step upper bound: 'Weight 30–220 kg'. " +
                "The 220.0 boundary value must encode and decode without loss."
        )
    }
}
