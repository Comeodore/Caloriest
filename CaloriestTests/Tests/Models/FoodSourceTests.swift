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
                       "CLAUDE.md §6: FoodSource is 'userCreated|zakaz|silpo|off|gemini' — " +
                           "raw value must be exactly 'zakaz'. Catches a typo'd raw string.")
    }

    func test_foodSource_rawValue_silpo_expectedFromSpec() {
        XCTAssertEqual(FoodSource.silpo.rawValue, "silpo",
                       "CLAUDE.md §6: FoodSource is 'userCreated|zakaz|silpo|off|gemini' — " +
                           "raw value must be exactly 'silpo'. Catches a typo'd raw string.")
    }

    func test_foodSource_rawValue_gemini_expectedFromSpec() {
        XCTAssertEqual(FoodSource.gemini.rawValue, "gemini",
                       "CLAUDE.md §6: FoodSource wire raw value for gemini must be exactly 'gemini'")
    }

    func test_foodSource_rawValue_off_expectedFromSpec() {
        XCTAssertEqual(FoodSource.off.rawValue, "off",
                       "docs/decisions/food-data-source.md rev 2.3: '.off added' — Open Food Facts' wire raw " +
                           "value must be exactly 'off'. Catches a typo'd raw string like 'OFF' or 'openFoodFacts'.")
    }

    func test_foodSource_allCases_hasExactlyFiveCases_expectedFromSpec() {
        XCTAssertEqual(FoodSource.allCases.count, 5,
                       "docs/decisions/food-data-source.md rev 2.3 + CLAUDE.md: FoodSource is exactly " +
                           "'userCreated|zakaz|silpo|off|gemini' — 5 cases, '.system' removed. " +
                           "Catches a stray case left over from the .system removal, or a missing case.")
    }

    func test_foodSource_allCases_matchesExactSpecSet_expectedFromSpec() {
        XCTAssertEqual(Set(FoodSource.allCases), Set([.userCreated, .zakaz, .silpo, .off, .gemini]),
                       "docs/decisions/food-data-source.md rev 2.3: FoodSource is EXACTLY " +
                           "userCreated|zakaz|silpo|off|gemini, no more, no less. Catches the count staying 5 while " +
                           "the actual case membership drifted (e.g. a case swapped for a different one).")
    }

    func test_foodSource_decode_off_fromWireDict_returnsOff_expectedFromSpec() throws {
        let dict: [String: Any] = [
            "name": "OFF Product",
            "per100g": ["kcal": 150.0, "p": 6.0, "f": 3.0, "c": 20.0],
            "source": "off",
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dict, as: Food.self, documentPath: "users/uid/foods/off-1")
        XCTAssertEqual(decoded.source, .off,
                       "docs/decisions/food-data-source.md rev 2.3: a document with source:'off' must decode to FoodSource.off.")
    }

    func test_foodSource_decode_legacySystemRawValue_throwsDecodingError_expectedFromSpec() {
        let dict: [String: Any] = [
            "name": "Legacy System Product",
            "per100g": ["kcal": 100.0, "p": 5.0, "f": 2.0, "c": 15.0],
            "source": "system",
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        XCTAssertThrowsError(
            try firestoreDecodeDict(dict, as: Food.self, documentPath: "users/uid/foods/legacy-system"),
            "docs/decisions/food-data-source.md rev 2.3: '.system removed' — decoding is now strict synthesized " +
                "raw-value Codable, so the old catch-all raw value 'system' has nothing to map to and MUST throw " +
                "rather than silently resolving. Catches a lenient init(from:) shim being reintroduced."
        ) { error in
            guard case DecodingError.dataCorrupted = error else {
                XCTFail("Expected DecodingError.dataCorrupted for an unrecognised FoodSource raw value, got \(error)")
                return
            }
        }
    }

    func test_foodSource_decode_legacyTkRawValue_throwsDecodingError_expectedFromSpec() {
        let dict: [String: Any] = [
            "name": "Legacy tk Product",
            "per100g": ["kcal": 90.0, "p": 3.0, "f": 1.0, "c": 14.0],
            "source": "tk",
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        XCTAssertThrowsError(
            try firestoreDecodeDict(dict, as: Food.self, documentPath: "users/uid/foods/legacy-tk"),
            "docs/decisions/food-data-source.md rev 2.3: 'tk' was removed from FoodSource in rev 2.0 and has no " +
                "case to map to under strict decoding — a stored 'tk' string must throw, never resurrect the " +
                "removed case and never fall back to a default."
        ) { error in
            guard case DecodingError.dataCorrupted = error else {
                XCTFail("Expected DecodingError.dataCorrupted for a historical 'tk' raw value, got \(error)")
                return
            }
        }
    }

    func test_foodSource_decode_completelyUnknownRawValue_throwsDecodingError_expectedFromSpec() {
        let dict: [String: Any] = [
            "name": "Future Source Product",
            "per100g": ["kcal": 100.0, "p": 5.0, "f": 2.0, "c": 15.0],
            "source": "futureSource",
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        XCTAssertThrowsError(
            try firestoreDecodeDict(dict, as: Food.self, documentPath: "users/uid/foods/future-source"),
            "docs/decisions/food-data-source.md rev 2.3: 'when the proxy adds a source, the client enum gains the " +
                "case in the same release — no defensive mislabeling.' An entirely unrecognised raw value must " +
                "throw so a schema drift surfaces immediately instead of silently mislabeling the food."
        ) { error in
            guard case DecodingError.dataCorrupted = error else {
                XCTFail("Expected DecodingError.dataCorrupted for an unrecognised FoodSource raw value, got \(error)")
                return
            }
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
                       "CLAUDE.md §6: a document with source:'zakaz' must decode to FoodSource.zakaz")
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
                       "CLAUDE.md §6: a document with source:'silpo' must decode to FoodSource.silpo")
    }
}
