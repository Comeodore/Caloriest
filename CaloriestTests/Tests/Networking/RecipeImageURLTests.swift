import XCTest
@testable import Caloriest

@MainActor
final class RecipeImageURLTests: BaseTestCase {

    private static let host = "caloriest-api.comeodore.services"
    private static let validId22 = "N3xR7hQ_9mZpT2yLwKd5fA"
    private static let validId64 = String(repeating: "A", count: 64)
    private static let invalidId65 = String(repeating: "A", count: 65)

    func test_id_dotDot_returnsNil() {
        XCTAssertNil(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/recipe-image/.."),
            "Security: a literal '..' id segment must never validate — '.' is outside the alnum/_/- allow-list and a " +
                "path-traversal id must fail closed."
        )
    }

    func test_id_percentEncodedDotDot_returnsNil() {
        XCTAssertNil(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/recipe-image/%2E%2E"),
            "Security: a percent-encoded '..' must not smuggle past validation by hiding the traversal behind " +
                "percent-encoding."
        )
    }

    func test_id_percentEncodedSlashTraversal_returnsNil() {
        XCTAssertNil(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/recipe-image/a%2F..%2Fb"),
            "Security: 'a%2F..%2Fb' decodes to 'a/../b' — an encoded extra path separator smuggling a traversal must " +
                "fail closed."
        )
    }

    func test_id_nullByteEncoded_returnsNil() {
        XCTAssertNil(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/recipe-image/x%00y"),
            "Security: a percent-encoded NUL byte inside the id must fail closed, never reach a downstream file-path " +
                "or C-string API with a truncated/injected value."
        )
    }

    func test_id_reencodedAliasPercent41_returnsNil() {
        XCTAssertNil(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/recipe-image/%41"),
            "Security: '%41' is a re-encoded alias of the literal 'A' — any percent-encoding present in the id " +
                "segment at all must be rejected (a legitimate token_urlsafe id never contains a raw '%'), closing " +
                "off double-encoding smuggling tricks generally, not just the '..' case."
        )
    }

    func test_id_emptyId_returnsNil() {
        XCTAssertNil(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/recipe-image/"),
            "Security: an empty id segment (trailing slash, nothing after it) must be rejected: an id has 1 to 64 characters."
        )
    }

    func test_id_65CharId_returnsNil() {
        XCTAssertNil(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/recipe-image/\(Self.invalidId65)"),
            "Security: 65 characters is one more than an id may have (^[A-Za-z0-9_-]{1,64}$)."
        )
    }

    func test_id_httpScheme_returnsNil() {
        XCTAssertNil(
            RecipeImageURL.id(from: "http://\(Self.host)/v1/recipe-image/\(Self.validId22)"),
            "Security: plain http (no TLS) must be rejected even with an otherwise-valid id and host."
        )
    }

    func test_id_foreignHost_returnsNil() {
        XCTAssertNil(
            RecipeImageURL.id(from: "https://evil.example.com/v1/recipe-image/\(Self.validId22)"),
            "Security: any host other than the exact proxy host must be rejected."
        )
    }

    func test_id_port8443_returnsNil() {
        XCTAssertNil(
            RecipeImageURL.id(from: "https://\(Self.host):8443/v1/recipe-image/\(Self.validId22)"),
            "Security: an explicit non-standard port (8443) must be rejected — only nil (implicit) or the canonical " +
                "443 are accepted for https."
        )
    }

    func test_id_extraPathSegments_returnsNil() {
        XCTAssertNil(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/recipe-image/\(Self.validId22)/extra"),
            "Security: a trailing extra path segment after the id must be rejected, not silently truncated to the " +
                "first segment."
        )
    }

    func test_id_wrongPrefix_returnsNil() {
        XCTAssertNil(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/image/\(Self.validId22)"),
            "Security: '/v1/image/{slug}' is the UNRELATED packshot path (FoodImageCachePolicy) — it must never be " +
                "accepted as a recipe-image URL, and vice versa."
        )
    }

    func test_address_isMadeOnlyOfAnIdOfTheServer() {
        XCTAssertEqual(RecipeImageURL.canonical(id: Self.validId22), "https://\(Self.host)/v1/recipe-image/\(Self.validId22)")
        for id in ["", ".", "..", "a/b", "../a", "a%2Fb", "a?b", "a#b", "a b", "Ж", Self.invalidId65] {
            XCTAssertNil(RecipeImageURL.canonical(id: id), "An id has 1 to 64 characters of A-Z, a-z, 0-9, _ and -: \(id)")
        }
    }

    func test_id_plain22CharBase64urlId_returnsId() {
        XCTAssertEqual(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/recipe-image/\(Self.validId22)"),
            Self.validId22,
            "A plain token_urlsafe-shaped 22-char id (matching ^[A-Za-z0-9_-]{1,64}$) on the canonical host must " +
                "extract exactly that id."
        )
    }

    func test_id_64CharId_atUpperBoundary_returnsId() {
        XCTAssertEqual(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/recipe-image/\(Self.validId64)"),
            Self.validId64,
            "64 characters is the inclusive ceiling — it must be accepted, not just 65 rejected."
        )
    }

    func test_id_uppercaseHostWithQueryAndFragment_idExtractionStillSucceeds() {
        let url = "https://\(Self.host.uppercased())/v1/recipe-image/\(Self.validId22)?w=200#preview"
        XCTAssertEqual(
            RecipeImageURL.id(from: url),
            Self.validId22,
            "Must pass: an uppercased host plus a query/fragment must still extract the id — host comparison is " +
                "case-insensitive (RFC 3986 §3.2.2) and query/fragment never touch the path."
        )
    }
}
