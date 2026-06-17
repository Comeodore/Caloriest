import XCTest
@testable import Caloriest

@MainActor
final class RecipeShareLinkBuilderTests: BaseTestCase {

    private func simpleDish(name: String = "Test Dish") -> Dish {
        let ingredient = DishIngredient(
            ingredientId: nil,
            name: "Flour",
            brand: nil,
            grams: 100,
            per100g: CachedMacros(kcal: 364, p: 10, f: 1, c: 76),
            isLiquid: nil,
            emoji: nil
        )
        let portion = RecipeIngredientPortion(grams: 100, per100g: ingredient.per100g)
        let rawWeight = RecipeMath.rawWeight(of: [portion])
        let totals = RecipeMath.totals(of: [portion])
        let per100g = RecipeMath.per100g(
            totals: totals,
            effectiveWeight: RecipeMath.effectiveWeight(rawWeight: rawWeight, cookedWeightG: nil)
        )
        return Dish(
            id: nil,
            name: name,
            emoji: nil,
            ingredients: [ingredient],
            rawWeightG: rawWeight,
            cookedWeightG: nil,
            totals: totals,
            per100g: per100g,
            isLiquid: nil,
            createdAt: nil,
            updatedAt: nil
        )
    }

    func test_customSchemeURL_producesCaloriestImportSchemeAndHost_expectedFromSpec() throws {
        let url = try RecipeShareLinkBuilder.customSchemeURL(for: [simpleDish()])
        XCTAssertEqual(url.scheme, "caloriest",
                       "ADR recipe-sharing.md: custom URL scheme is 'caloriest' (Info.plist registered). " +
                           "Mutant: scheme hard-coded to a different value.")
        XCTAssertEqual(url.host, "import",
                       "ADR: URL host is 'import' so the URL reads caloriest://import?d=…. " +
                           "Mutant: host omitted → parseImportURL rejects the URL.")
    }

    func test_customSchemeURL_containsPayloadQueryItem_expectedFromSpec() throws {
        let url = try RecipeShareLinkBuilder.customSchemeURL(for: [simpleDish()])
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let dParam = components.queryItems?.first { $0.name == "d" }
        XCTAssertNotNil(dParam?.value,
                        "ADR: URL must carry query item 'd' whose value is the base64url payload. " +
                            "Mutant: query item key changed from 'd' → parseImportURL returns nil.")
        let value = try XCTUnwrap(dParam?.value)
        XCTAssertFalse(value.isEmpty,
                       "ADR: the 'd' query value must be non-empty (the encoded payload). " +
                           "Mutant: encode result not attached to the URL.")
    }

    func test_parseImportURL_validCaloristScheme_returnsPayload_expectedFromSpec() throws {
        let url = try RecipeShareLinkBuilder.customSchemeURL(for: [simpleDish()])
        let payload = RecipeShareLinkBuilder.parseImportURL(url)
        XCTAssertNotNil(payload,
                        "ADR recipe-sharing.md: a URL produced by customSchemeURL must be parseable by " +
                            "parseImportURL. Mutant: parseImportURL checks host case-sensitively while " +
                            "customSchemeURL writes lower-case → nil returned.")
    }

    func test_parseImportURL_wrongScheme_returnsNil_expectedFromSpec() throws {
        let wrongSchemeURL = try XCTUnwrap(URL(string: "http://import?d=abc123"))
        XCTAssertNil(
            RecipeShareLinkBuilder.parseImportURL(wrongSchemeURL),
            "ADR: only 'caloriest' scheme is valid. http:// must return nil. " +
                "Mutant: scheme check omitted → http links parsed as import URLs."
        )
    }

    func test_parseImportURL_wrongHost_returnsNil_expectedFromSpec() throws {
        let wrongHostURL = try XCTUnwrap(URL(string: "caloriest://share?d=abc123"))
        XCTAssertNil(
            RecipeShareLinkBuilder.parseImportURL(wrongHostURL),
            "ADR: host must be 'import'. 'share' host must return nil. " +
                "Mutant: host check omitted → any caloriest:// URL parsed as import."
        )
    }

    func test_parseImportURL_missingQueryParam_returnsNil_expectedFromSpec() throws {
        let noParamURL = try XCTUnwrap(URL(string: "caloriest://import"))
        XCTAssertNil(
            RecipeShareLinkBuilder.parseImportURL(noParamURL),
            "ADR: URL with correct scheme/host but no 'd' query item must return nil. " +
                "Mutant: nil query items crash or return empty string instead of nil."
        )
    }

    func test_customSchemeURL_roundTripsViaParseImportURLAndDecode_expectedFromSpec() throws {
        let dish = simpleDish(name: "Round-trip Dish")
        let url = try RecipeShareLinkBuilder.customSchemeURL(for: [dish])
        let payload = try XCTUnwrap(
            RecipeShareLinkBuilder.parseImportURL(url),
            "ADR: a URL built by customSchemeURL must be parseable by parseImportURL."
        )
        let dishes = try RecipeShareCodec.decode(payload)
        XCTAssertEqual(dishes.count, 1,
                       "ADR: full link round-trip encode→URL→parseImportURL→decode must yield the original count. " +
                           "Mutant: URL percent-encoding corrupts the base64url payload so decode throws.")
        XCTAssertEqual(dishes[0].name, "Round-trip Dish",
                       "ADR: dish name must survive the full link round-trip. " +
                           "Mutant: URL encoding of the payload swaps '+' and '-', breaking base64url.")
    }

    func test_payloadData_roundTripsViaDecodeData_expectedFromSpec() throws {
        let dish = simpleDish(name: "AirDrop Dish")
        let data = try RecipeShareLinkBuilder.payloadData(for: [dish])
        XCTAssertFalse(data.isEmpty,
                       "ADR recipe-sharing.md §v1 AirDrop channel: payloadData produces UTF-8 bytes of the base64url string. " +
                           "Mutant: empty data returned.")
        let dishes = try RecipeShareLinkBuilder.decode(data: data)
        XCTAssertEqual(dishes.count, 1,
                       "ADR §AirDrop: the raw-file channel must round-trip: payloadData→decode(data:)→[Dish]. " +
                           "Mutant: payloadData uses wrong encoding (e.g. UTF-16) so decode(data:) fails to parse.")
        XCTAssertEqual(dishes[0].name, "AirDrop Dish",
                       "ADR: name must survive the AirDrop channel round-trip. " +
                           "Mutant: data/string conversion flips encoding.")
    }

    func test_payloadData_isUTF8EncodingOfBase64urlString_expectedFromSpec() throws {
        let dish = simpleDish()
        let data = try RecipeShareLinkBuilder.payloadData(for: [dish])
        let string = try XCTUnwrap(
            String(bytes: data, encoding: .utf8),
            "ADR §AirDrop channel: payloadData is the UTF-8 encoding of the base64url string. " +
                "Mutant: data uses UTF-16 or Latin-1 → String(bytes:encoding:.utf8) returns nil."
        )
        XCTAssertFalse(string.contains("="),
                       "ADR: the codec strips base64 padding '=' chars (no-padding base64url). " +
                           "Mutant: padding retained → URL query encoding breaks '='.")
        XCTAssertFalse(string.contains("+") || string.contains("/"),
                       "ADR: base64url uses '-'/'_' instead of '+'/'/' (RFC 4648 §5). " +
                           "Mutant: standard base64 used instead of base64url → URL parsing corrupts payload.")
    }

    func test_parseImportURL_uppercaseScheme_returnsPayload_expectedFromSpec() throws {
        let url = try RecipeShareLinkBuilder.customSchemeURL(for: [simpleDish()])
        let urlString = try XCTUnwrap(url.absoluteString)
        let uppercased = try XCTUnwrap(URL(string: urlString.replacingOccurrences(of: "caloriest://", with: "CALORIEST://")))
        let payload = RecipeShareLinkBuilder.parseImportURL(uppercased)
        XCTAssertNotNil(payload,
                        "ADR: parseImportURL lowercases the scheme before comparison — should accept CALORIEST:// too. " +
                            "Mutant: case-sensitive scheme check rejects legitimate URLs from some iOS systems.")
    }
}
