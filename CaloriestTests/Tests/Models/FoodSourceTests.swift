@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class FoodSourceTests: FirestoreTestCase {

    func test_foodSource_rawValue_userCreated_expectedFromSpec() {
        XCTAssertEqual(FoodSource.userCreated.rawValue, "userCreated",
                       "CLAUDE.md §6: FoodSource wire raw value for userCreated must be exactly 'userCreated'")
    }

    func test_foodSource_rawValue_zakaz_expectedFromSpec() {
        XCTAssertEqual(FoodSource.zakaz.rawValue, "zakaz",
                       "CLAUDE.md §6: FoodSource rev-2.0 wire format adds 'zakaz' — raw value must be exactly 'zakaz'. " +
                           "Catches a typo'd raw string or the case being wired to the wrong literal.")
    }

    func test_foodSource_rawValue_silpo_expectedFromSpec() {
        XCTAssertEqual(FoodSource.silpo.rawValue, "silpo",
                       "CLAUDE.md §6: FoodSource rev-2.0 wire format adds 'silpo' — raw value must be exactly 'silpo'. " +
                           "Catches a typo'd raw string or the case being wired to the wrong literal.")
    }

    func test_foodSource_rawValue_gemini_expectedFromSpec() {
        XCTAssertEqual(FoodSource.gemini.rawValue, "gemini",
                       "CLAUDE.md §6: FoodSource wire raw value for gemini must be exactly 'gemini'")
    }

    func test_foodSource_rawValue_tk_expectedFromSpec() {
        XCTAssertEqual(FoodSource.tk.rawValue, "tk",
                       "CLAUDE.md §6: FoodSource wire raw value for tk (retained for decoding historical rows) must be exactly 'tk'")
    }

    func test_foodSource_rawValue_system_expectedFromSpec() {
        XCTAssertEqual(FoodSource.system.rawValue, "system",
                       "CLAUDE.md §6: FoodSource wire raw value for system must be exactly 'system'")
    }

    func test_foodSource_allSixCases_roundTripThroughFood_expectedFromSpec() throws {
        let specDefinedCasesAndRawValues: [(FoodSource, String)] = [
            (.userCreated, "userCreated"),
            (.zakaz, "zakaz"),
            (.silpo, "silpo"),
            (.gemini, "gemini"),
            (.tk, "tk"),
            (.system, "system")
        ]
        for (source, expectedRaw) in specDefinedCasesAndRawValues {
            let food = Food.makeMock(source: source)
            let encoded = try Firestore.Encoder().encode(food)
            let encodedRaw = try XCTUnwrap(encoded["source"] as? String,
                                           "source field must encode as a String for \(source)")
            XCTAssertEqual(encodedRaw, expectedRaw,
                           "CLAUDE.md §6: FoodSource.\(source) must encode on the wire as '\(expectedRaw)', not '\(encodedRaw)'")
            let decoded = try firestoreRoundTrip(food, documentPath: "users/uid/foods/\(expectedRaw)-food")
            XCTAssertEqual(decoded.source, source,
                           "CLAUDE.md §6: FoodSource.\(source) must round-trip back to itself, not fall through to another case")
        }
    }

    func test_foodSource_decode_zakaz_fromWireDict_returnsZakaz_expectedFromSpec() throws {
        let dict: [String: Any] = [
            "name": "Zakaz Product",
            "per100g": ["kcal": 120.0, "p": 4.0, "f": 3.0, "c": 18.0],
            "source": "zakaz",
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dict, as: Food.self, documentPath: "users/uid/foods/zakaz-1")
        XCTAssertEqual(decoded.source, .zakaz,
                       "CLAUDE.md §6: a document with source:'zakaz' must decode to FoodSource.zakaz, " +
                           "not fall through the unknown-raw branch to .system")
    }

    func test_foodSource_decode_silpo_fromWireDict_returnsSilpo_expectedFromSpec() throws {
        let dict: [String: Any] = [
            "name": "Silpo Product",
            "per100g": ["kcal": 200.0, "p": 8.0, "f": 6.0, "c": 25.0],
            "source": "silpo",
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dict, as: Food.self, documentPath: "users/uid/foods/silpo-1")
        XCTAssertEqual(decoded.source, .silpo,
                       "CLAUDE.md §6: a document with source:'silpo' must decode to FoodSource.silpo, " +
                           "not fall through the unknown-raw branch to .system")
    }

    func test_foodSource_decode_legacyTkProxy_returnsTk_expectedFromSpec() throws {
        let dict: [String: Any] = [
            "name": "Legacy tkProxy Product",
            "per100g": ["kcal": 90.0, "p": 3.0, "f": 1.0, "c": 14.0],
            "source": "tkProxy",
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dict, as: Food.self, documentPath: "users/uid/foods/legacy-tkproxy")
        XCTAssertEqual(decoded.source, .tk,
                       "CLAUDE.md §6: legacy raw 'tkProxy' must map to .tk via the defensive shim, " +
                           "not decode to .system or throw")
    }

    func test_foodSource_decode_legacyOpenFoodFacts_returnsTk_expectedFromSpec() throws {
        let dict: [String: Any] = [
            "name": "Legacy OFF Product",
            "per100g": ["kcal": 95.0, "p": 4.0, "f": 2.0, "c": 12.0],
            "source": "openFoodFacts",
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dict, as: Food.self, documentPath: "users/uid/foods/legacy-off")
        XCTAssertEqual(decoded.source, .tk,
                       "CLAUDE.md §6: legacy raw 'openFoodFacts' must map to .tk via the defensive shim, " +
                           "not decode to .system or throw")
    }

    func test_foodSource_decode_unknownRawOFF_returnsSystem_expectedFromSpec() throws {
        let dict: [String: Any] = [
            "name": "Unknown Source Product A",
            "per100g": ["kcal": 100.0, "p": 5.0, "f": 2.0, "c": 15.0],
            "source": "OFF",
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dict, as: Food.self, documentPath: "users/uid/foods/unknown-off")
        XCTAssertEqual(decoded.source, .system,
                       "CLAUDE.md §6: an unrecognised raw value ('OFF', distinct from the exact legacy alias " +
                           "'openFoodFacts') must map to .system, not .tk — catches an over-broad legacy-alias match")
    }

    func test_foodSource_decode_unknownRawTotallyUnknown_returnsSystem_expectedFromSpec() throws {
        let dict: [String: Any] = [
            "name": "Unknown Source Product B",
            "per100g": ["kcal": 110.0, "p": 6.0, "f": 3.0, "c": 16.0],
            "source": "totally-unknown",
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dict, as: Food.self, documentPath: "users/uid/foods/unknown-totally")
        XCTAssertEqual(decoded.source, .system,
                       "CLAUDE.md §6: any unrecognised raw value must map to .system, never throw. " +
                           "Catches a decoder that only special-cases specific unknown strings")
    }

    func test_foodSource_decode_neverThrows_forGarbageOrCaseMismatchedStrings_expectedFromSpec() {
        let garbageRawValues = ["", "ZAKAZ", "Silpo", "null", "userCreated ", " tk"]
        for garbageRaw in garbageRawValues {
            let dict: [String: Any] = [
                "name": "Garbage Source Product",
                "per100g": ["kcal": 50.0, "p": 2.0, "f": 1.0, "c": 8.0],
                "source": garbageRaw,
                "createdAt": NSNull(),
                "updatedAt": NSNull()
            ]
            XCTAssertNoThrow(
                try firestoreDecodeDict(dict, as: Food.self, documentPath: "users/uid/foods/garbage"),
                "CLAUDE.md §6: FoodSource.init(from:) must never throw for any raw string, including " +
                    "case-mismatched near-misses of real cases ('\(garbageRaw)')"
            )
            let decoded = try? firestoreDecodeDict(dict, as: Food.self, documentPath: "users/uid/foods/garbage")
            XCTAssertEqual(decoded?.source, .system,
                           "CLAUDE.md §6: a case-mismatched or empty raw value ('\(garbageRaw)') is not an exact " +
                               "match for any known case or legacy alias, so it must map to .system, not silently " +
                               "coerce to the nearest-looking real case")
        }
    }
}
