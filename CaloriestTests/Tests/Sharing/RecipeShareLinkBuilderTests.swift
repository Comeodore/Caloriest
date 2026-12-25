import XCTest
@testable import Caloriest

@MainActor
final class RecipeShareLinkBuilderTests: BaseTestCase {

    private let validToken = "AbCdEfGhIjKlMnOpQrStUv"
    private let expectedScheme = "https"
    private let expectedHost = "caloriest-api.comeodore.services"
    private let expectedPathPrefix = "r"

    func test_universalLink_validToken_producesHttpsCaloriestDomain_expectedFromSpec() throws {
        let built = try XCTUnwrap(
            RecipeShareLinkBuilder.universalLink(token: validToken),
            "Spec §7.8: universalLink(token:) must return a non-nil URL for a valid token."
        )
        XCTAssertEqual(built.scheme, expectedScheme,
                       "Spec §7.8: v2 transport is Universal Link; scheme must be 'https'. " +
                           "Mutant: scheme set to 'http' → Universal Link entitlement won't match.")
        XCTAssertEqual(built.host, expectedHost,
                       "Spec §7.8 + plan §Architecture: domain is 'caloriest-api.comeodore.services'. " +
                           "Mutant: host mistyped ('caloriest.comeodore.service') → AASA lookup fails, link never opens the app.")
    }

    func test_universalLink_validToken_pathIsPrefixedWithR_expectedFromSpec() throws {
        let built = try XCTUnwrap(
            RecipeShareLinkBuilder.universalLink(token: validToken),
            "universalLink must return non-nil for a valid token."
        )
        let components = built.pathComponents.filter { $0 != "/" }
        XCTAssertEqual(components.count, 2,
                       "Spec §7.8: path must be '/r/<token>' — exactly two path components [r, token]. " +
                           "Mutant: prefix omitted → path is '/<token>' (one component), parseImportToken guard fails.")
        XCTAssertEqual(components.first, expectedPathPrefix,
                       "Spec §7.8: first path component must be 'r'. " +
                           "Mutant: prefix is 'recipe' → AASA pattern '/r/*' doesn't match → Universal Link fails.")
        XCTAssertEqual(components.last, validToken,
                       "Spec §7.8: second path component must equal the token. " +
                           "Mutant: token percent-encoded differently → parseImportToken returns a different string.")
    }

    func test_parseImportToken_validUniversalLink_returnsToken_expectedFromSpec() throws {
        let built = try XCTUnwrap(
            RecipeShareLinkBuilder.universalLink(token: validToken),
            "universalLink must return non-nil for a valid token."
        )
        let token = RecipeShareLinkBuilder.parseImportToken(built)
        XCTAssertEqual(token, validToken,
                       "Spec §7.8: parseImportToken applied to a URL built by universalLink must return the original token. " +
                           "Mutant: percent-encoding in the URL corrupts the token, returned value differs.")
    }

    func test_parseImportToken_wrongScheme_http_returnsNil_expectedFromSpec() throws {
        let url = try XCTUnwrap(
            URL(string: "http://caloriest-api.comeodore.services/r/\(validToken)"),
            "Test precondition: URL must parse."
        )
        XCTAssertNil(
            RecipeShareLinkBuilder.parseImportToken(url),
            "Spec §7.8: only 'https' scheme is valid for Universal Link import. " +
                "http:// must return nil. " +
                "Mutant: scheme guard absent → http links parsed as import URLs, enabling token spoofing via http redirect."
        )
    }

    func test_parseImportToken_wrongHost_returnsNil_expectedFromSpec() throws {
        let url = try XCTUnwrap(
            URL(string: "https://evil.comeodore.services/r/\(validToken)"),
            "Test precondition: URL must parse."
        )
        XCTAssertNil(
            RecipeShareLinkBuilder.parseImportToken(url),
            "Spec §7.8: host must be exactly 'caloriest-api.comeodore.services'. " +
                "Wrong host must return nil. " +
                "Mutant: host check omitted → any HTTPS URL with /r/<token> path treated as an import."
        )
    }

    func test_parseImportToken_missingRPrefix_returnsNil_expectedFromSpec() throws {
        let url = try XCTUnwrap(
            URL(string: "https://caloriest-api.comeodore.services/\(validToken)"),
            "Test precondition: URL must parse."
        )
        XCTAssertNil(
            RecipeShareLinkBuilder.parseImportToken(url),
            "Spec §7.8: path must start with '/r/'. " +
                "A URL like '/token' (no 'r' prefix) must return nil. " +
                "Mutant: prefix check absent → any /path token treated as import."
        )
    }

    func test_parseImportToken_wrongPathPrefix_returnsNil_expectedFromSpec() throws {
        let url = try XCTUnwrap(
            URL(string: "https://caloriest-api.comeodore.services/recipe/\(validToken)"),
            "Test precondition: URL must parse."
        )
        XCTAssertNil(
            RecipeShareLinkBuilder.parseImportToken(url),
            "Spec §7.8: first path component must be 'r'. 'recipe' prefix returns nil. " +
                "Mutant: any single-segment prefix accepted."
        )
    }

    func test_parseImportToken_noPathToken_returnsNil_expectedFromSpec() throws {
        let url = try XCTUnwrap(
            URL(string: "https://caloriest-api.comeodore.services/r/"),
            "Test precondition: URL must parse."
        )
        XCTAssertNil(
            RecipeShareLinkBuilder.parseImportToken(url),
            "Spec §7.8: URL with correct scheme/host/prefix but empty token segment must return nil. " +
                "Mutant: empty token returned as '' → Firestore fetch with '' id."
        )
    }
}
