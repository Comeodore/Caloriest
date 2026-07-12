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
