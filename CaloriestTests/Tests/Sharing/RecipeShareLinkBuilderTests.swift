import XCTest
@testable import Caloriest

@MainActor
final class RecipeShareLinkBuilderTests: BaseTestCase {

    private let validToken = "AbCdEfGhIjKlMnOpQrStUv"

    func test_parseImportToken_validUniversalLink_returnsToken() throws {
        let built = try XCTUnwrap(
            RecipeShareLinkBuilder.universalLink(token: validToken),
            "universalLink must return non-nil for a valid token."
        )
        let token = RecipeShareLinkBuilder.parseImportToken(built)
        XCTAssertEqual(token, validToken,
                       "parseImportToken applied to a URL built by universalLink must return the original token.")
    }

    func test_parseImportToken_wrongHost_returnsNil() throws {
        let url = try XCTUnwrap(
            URL(string: "https://evil.comeodore.services/r/\(validToken)"),
            "Test precondition: URL must parse."
        )
        XCTAssertNil(
            RecipeShareLinkBuilder.parseImportToken(url),
            "Host must be exactly 'caloriest-api.comeodore.services': a link to another host is no import."
        )
    }

    func test_parseImportToken_anythingButATokenOfTheServer_returnsNil() throws {
        let refused = [
            "no token": "",
            "dot segment": "..",
            "encoded dot segment": "%2E%2E",
            "encoded slash": "AbCdEfGhIj%2F..%2FOpQrStUv",
            "encoded letter": "%41bCdEfGhIjKlMnOpQrStUv",
            "double encoding": "%252E%252E",
            "over 64 characters": String(repeating: "a", count: 65),
            "character outside the alphabet": validToken.dropLast() + "."
        ]
        for (shape, segment) in refused {
            let url = try XCTUnwrap(URL(string: "https://caloriest-api.comeodore.services/r/\(segment)"), shape)
            XCTAssertNil(
                RecipeShareLinkBuilder.parseImportToken(url),
                "Only 1 to 64 characters of A-Z, a-z, 0-9, _ and - are a token: \(shape)."
            )
        }
    }
}
