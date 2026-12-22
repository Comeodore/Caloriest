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
