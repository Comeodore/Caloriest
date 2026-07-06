import XCTest
@testable import Caloriest

@MainActor
final class MacroTargetsGCodableTests: BaseTestCase {

    func test_encode_usesShortWireKeys_p_f_c_perSchema6_expectedFromSpec() throws {
        let original = MacroTargetsG(protein: 150.0, fat: 66.5, carbs: 200.25)
        let data = try JSONEncoder().encode(original)
        let json = try XCTUnwrap(
            try JSONSerialization.jsonObject(with: data) as? [String: Any]
        )
        XCTAssertEqual(
            Set(json.keys), Set(["p", "f", "c"]),
            "CLAUDE.md §6 macro dicts use short wire keys 'p'/'f'/'c' (matches diary cachedMacros " +
                "and macroSplit conventions). Catches CodingKeys reverting to the long property names " +
                "protein/fat/carbs, which would silently break every downstream Firestore read of this field."
        )
    }

    func test_roundTrip_preservesAllThreeGramValues_expectedFromSpec() throws {
        let original = MacroTargetsG(protein: 150.0, fat: 66.5, carbs: 200.25)
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(MacroTargetsG.self, from: data)
        XCTAssertEqual(decoded, original,
                       "Encode→decode round trip must reproduce every field exactly. " +
                           "Catches a coding-key mismatch that would silently zero one field.")
    }

    func test_decode_fromHandBuiltWireDict_mapsKeysToCorrectProperties_expectedFromSpec() throws {
        let wireJSON = """
        {"p": 120.5, "f": 40.0, "c": 250.75}
        """
        let decoded = try JSONDecoder().decode(MacroTargetsG.self, from: Data(wireJSON.utf8))
        XCTAssertEqual(decoded.protein, 120.5, accuracy: 0.001,
                       "Wire key 'p' must decode into the 'protein' property. " +
                           "Catches p/f/c mapped to the wrong Swift property (e.g. 'p' → fat).")
        XCTAssertEqual(decoded.fat, 40.0, accuracy: 0.001,
                       "Wire key 'f' must decode into the 'fat' property.")
        XCTAssertEqual(decoded.carbs, 250.75, accuracy: 0.001,
                       "Wire key 'c' must decode into the 'carbs' property.")
    }

    func test_decode_missingKey_throwsRatherThanDefaultingToZero_expectedFromSpec() {
        let incompleteJSON = """
        {"p": 120.5, "f": 40.0}
        """
        XCTAssertThrowsError(
            try JSONDecoder().decode(MacroTargetsG.self, from: Data(incompleteJSON.utf8)),
            "MacroTargetsG has no Optional fields and no custom init(from:) default-filling — a document " +
                "missing 'c' must fail to decode rather than silently materializing carbs=0, which would " +
                "misrepresent a real stored macro target as zero (CLAUDE.md §1 honest-numbers rule)."
        )
    }

    func test_equatable_differsWhenAnySingleComponentDiffers_expectedFromSpec() {
        let base = MacroTargetsG(protein: 100, fat: 50, carbs: 150)
        XCTAssertNotEqual(base, MacroTargetsG(protein: 101, fat: 50, carbs: 150),
                          "Equatable must be field-sensitive on protein.")
        XCTAssertNotEqual(base, MacroTargetsG(protein: 100, fat: 51, carbs: 150),
                          "Equatable must be field-sensitive on fat.")
        XCTAssertNotEqual(base, MacroTargetsG(protein: 100, fat: 50, carbs: 151),
                          "Equatable must be field-sensitive on carbs.")
    }
}
