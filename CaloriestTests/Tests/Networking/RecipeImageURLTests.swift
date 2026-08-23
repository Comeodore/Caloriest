import XCTest
@testable import Caloriest

@MainActor
final class RecipeImageURLTests: BaseTestCase {

    private static let host = "caloriest-api.comeodore.services"
    private static let validId22 = "N3xR7hQ_9mZpT2yLwKd5fA"
    private static let validId64 = String(repeating: "A", count: 64)
    private static let invalidId65 = String(repeating: "A", count: 65)

    // MARK: - id(from:) — SECURITY table, must fail closed (nil)

    func test_id_dotDot_returnsNil_securitySpec() {
        XCTAssertNil(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/recipe-image/.."),
            "SECURITY table: a literal '..' id segment must never validate — '.' is outside the alnum/_/- allow-list " +
                "and a path-traversal id must fail closed. Mutant: '.' added to the allowed character set."
        )
    }

    func test_id_percentEncodedDotDot_returnsNil_securitySpec() {
        XCTAssertNil(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/recipe-image/%2E%2E"),
            "SECURITY table: a percent-encoded '..' must not smuggle past validation by hiding the traversal " +
                "behind percent-encoding. Mutant: the segment is percent-decoded before validation without re-checking."
        )
    }

    func test_id_percentEncodedSlashTraversal_returnsNil_securitySpec() {
        XCTAssertNil(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/recipe-image/a%2F..%2Fb"),
            "SECURITY table: 'a%2F..%2Fb' decodes to 'a/../b' — an encoded extra path separator smuggling a " +
                "traversal must fail closed."
        )
    }

    func test_id_nullByteEncoded_returnsNil_securitySpec() {
        XCTAssertNil(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/recipe-image/x%00y"),
            "SECURITY table: a percent-encoded NUL byte inside the id must fail closed, never reach a downstream " +
                "file-path or C-string API with a truncated/injected value."
        )
    }

    func test_id_reencodedAliasPercent41_returnsNil_securitySpec() {
        XCTAssertNil(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/recipe-image/%41"),
            "SECURITY table: '%41' is a re-encoded alias of the literal 'A' — any percent-encoding present in the " +
                "id segment at all must be rejected (a legitimate token_urlsafe id never contains a raw '%'), " +
                "closing off double-encoding smuggling tricks generally, not just the '..' case."
        )
    }

    func test_id_emptyId_returnsNil_securitySpec() {
        XCTAssertNil(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/recipe-image/"),
            "SECURITY table: an empty id segment (trailing slash, nothing after it) must fail the 1...64 length " +
                "floor. Mutant: idLengthRange starts at 0."
        )
    }

    func test_id_65CharId_returnsNil_securitySpec() {
        XCTAssertNil(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/recipe-image/\(Self.invalidId65)"),
            "SECURITY table: 65 characters is one past the documented ^[A-Za-z0-9_-]{1,64}$ ceiling. " +
                "Mutant: idLengthRange upper bound off-by-one at 65."
        )
    }

    func test_id_httpScheme_returnsNil_securitySpec() {
        XCTAssertNil(
            RecipeImageURL.id(from: "http://\(Self.host)/v1/recipe-image/\(Self.validId22)"),
            "SECURITY table: plain http (no TLS) must be rejected even with an otherwise-valid id and host. " +
                "Mutant: the scheme check is dropped or accepts both http/https."
        )
    }

    func test_id_foreignHost_returnsNil_securitySpec() {
        XCTAssertNil(
            RecipeImageURL.id(from: "https://evil.example.com/v1/recipe-image/\(Self.validId22)"),
            "SECURITY table: any host other than the exact proxy host must be rejected. " +
                "Mutant: host check uses hasSuffix/hasPrefix/contains instead of exact equality."
        )
    }

    func test_id_port8443_returnsNil_securitySpec() {
        XCTAssertNil(
            RecipeImageURL.id(from: "https://\(Self.host):8443/v1/recipe-image/\(Self.validId22)"),
            "SECURITY table: an explicit non-standard port (8443) must be rejected — only nil (implicit) or the " +
                "canonical 443 are accepted for https. Mutant: any port is silently accepted."
        )
    }

    func test_id_extraPathSegments_returnsNil_securitySpec() {
        XCTAssertNil(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/recipe-image/\(Self.validId22)/extra"),
            "SECURITY table: a trailing extra path segment after the id must be rejected, not silently truncated " +
                "to the first segment. Mutant: the id is taken as only the first path component after the prefix."
        )
    }

    func test_id_wrongPrefix_returnsNil_securitySpec() {
        XCTAssertNil(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/image/\(Self.validId22)"),
            "SECURITY table: '/v1/image/{slug}' is the UNRELATED packshot path (FoodImageCachePolicy) — it must " +
                "never be accepted as a recipe-image URL, and vice versa. Mutant: the prefix check is a substring " +
                "match instead of an exact hasPrefix on '/v1/recipe-image/'."
        )
    }

    func test_id_nilString_returnsNil_securitySpec() {
        XCTAssertNil(
            RecipeImageURL.id(from: nil),
            "A nil urlString (no photo persisted) must return nil, never crash on a force-unwrap."
        )
    }

    func test_id_emptyString_returnsNil_securitySpec() {
        XCTAssertNil(
            RecipeImageURL.id(from: ""),
            "An empty string must fail the trimmedNonEmpty guard before even attempting URL parsing."
        )
    }

    func test_id_notAURL_returnsNil_securitySpec() {
        XCTAssertNil(
            RecipeImageURL.id(from: "not a url at all"),
            "A string that isn't parseable as a URL at all must return nil, not crash."
        )
    }

    // MARK: - id(from:) — must-pass cases

    func test_id_plain22CharBase64urlId_returnsId_expectedFromSpec() {
        XCTAssertEqual(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/recipe-image/\(Self.validId22)"),
            Self.validId22,
            "A plain token_urlsafe-shaped 22-char id (matching ^[A-Za-z0-9_-]{1,64}$) on the canonical host must " +
                "extract exactly that id. Mutant: id extraction off-by-one drops the first/last character."
        )
    }

    func test_id_64CharId_atUpperBoundary_returnsId_expectedFromSpec() {
        XCTAssertEqual(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/recipe-image/\(Self.validId64)"),
            Self.validId64,
            "64 characters is the documented inclusive ceiling — it must be accepted, not just 65 rejected. " +
                "Mutant: idLengthRange upper bound off-by-one at 63."
        )
    }

    func test_id_singleCharId_atLowerBoundary_returnsId_expectedFromSpec() {
        XCTAssertEqual(
            RecipeImageURL.id(from: "https://\(Self.host)/v1/recipe-image/a"),
            "a",
            "1 character is the documented inclusive floor of ^[A-Za-z0-9_-]{1,64}$."
        )
    }

    func test_id_explicitPort443_returnsId_expectedFromSpec() {
        XCTAssertEqual(
            RecipeImageURL.id(from: "https://\(Self.host):443/v1/recipe-image/\(Self.validId22)"),
            Self.validId22,
            "SECURITY table 'must pass': an explicit port 443 (the canonical https port written out) must be " +
                "accepted exactly like the implicit-port form. Mutant: any explicit port is rejected, including 443."
        )
    }

    func test_id_uppercaseHostWithQueryAndFragment_idExtractionStillSucceeds_expectedFromSpec() {
        let url = "https://\(Self.host.uppercased())/v1/recipe-image/\(Self.validId22)?w=200#preview"
        XCTAssertEqual(
            RecipeImageURL.id(from: url),
            Self.validId22,
            "SECURITY table 'must pass': an uppercased host plus a query/fragment must still extract the id — " +
                "host comparison is case-insensitive (RFC 3986 §3.2.2) and query/fragment never touch the path. " +
                "Mutant: host comparison is case-sensitive, or the id extraction swallows the query string."
        )
    }

    // MARK: - sanitized(_:)

    func test_sanitized_validId_returnsCanonicalURL_expectedFromSpec() {
        XCTAssertEqual(
            RecipeImageURL.sanitized("https://\(Self.host)/v1/recipe-image/\(Self.validId22)"),
            "https://\(Self.host)/v1/recipe-image/\(Self.validId22)",
            "Task spec: sanitized(_:) returns the canonical URL string for a valid input."
        )
    }

    func test_sanitized_uppercaseHostWithQueryAndFragment_normalizesToCanonicalForm_expectedFromSpec() {
        let dirty = "https://\(Self.host.uppercased())/v1/recipe-image/\(Self.validId22)?w=200#preview"
        XCTAssertEqual(
            RecipeImageURL.sanitized(dirty),
            "https://\(Self.host)/v1/recipe-image/\(Self.validId22)",
            "SECURITY table 'must pass': sanitized(_:) must normalize an uppercase host and strip any query/" +
                "fragment down to the canonical lowercase-host, no-query, no-fragment form. " +
                "Mutant: sanitized returns the input echoed verbatim instead of rebuilding the canonical string."
        )
    }

    func test_sanitized_explicitPort443_returnsCanonicalFormWithoutPort_expectedFromSpec() {
        XCTAssertEqual(
            RecipeImageURL.sanitized("https://\(Self.host):443/v1/recipe-image/\(Self.validId22)"),
            "https://\(Self.host)/v1/recipe-image/\(Self.validId22)",
            "An explicit :443 must be accepted and the canonical output must not carry the redundant port."
        )
    }

    func test_sanitized_foreignHost_returnsNil_securitySpec() {
        XCTAssertNil(
            RecipeImageURL.sanitized("https://evil.example.com/v1/recipe-image/\(Self.validId22)"),
            "SECURITY table: sanitized(_:) must fail closed on a foreign host exactly like id(from:) — a hostile " +
                "URL must never be echoed back as a persistable canonical string."
        )
    }

    func test_sanitized_pathTraversalId_returnsNil_securitySpec() {
        XCTAssertNil(
            RecipeImageURL.sanitized("https://\(Self.host)/v1/recipe-image/.."),
            "sanitized(_:) must share the same fail-closed validation as id(from:) — a traversal id must never " +
                "produce a canonical URL to persist."
        )
    }

    func test_sanitized_nilString_returnsNil() {
        XCTAssertNil(RecipeImageURL.sanitized(nil), "A nil input must sanitize to nil, never crash.")
    }

    // MARK: - isUserPhoto(url:)

    func test_isUserPhoto_validRecipeImageURL_returnsTrue_expectedFromSpec() throws {
        let url = try XCTUnwrap(URL(string: "https://\(Self.host)/v1/recipe-image/\(Self.validId22)"))
        XCTAssertTrue(
            RecipeImageURL.isUserPhoto(url),
            "A valid recipe-image URL must be recognised as a user photo (drives FoodImageDisplayStyle.photo)."
        )
    }

    func test_isUserPhoto_packshotImageURL_returnsFalse_expectedFromSpec() throws {
        let url = try XCTUnwrap(URL(string: "https://\(Self.host)/v1/image/some-slug"))
        XCTAssertFalse(
            RecipeImageURL.isUserPhoto(url),
            "The unrelated packshot '/v1/image/{slug}' form is never a user photo — must resolve false, driving " +
                "FoodImageDisplayStyle.packshot instead."
        )
    }

    func test_isUserPhoto_foreignHostURL_returnsFalse_securitySpec() throws {
        let url = try XCTUnwrap(URL(string: "https://evil.example.com/v1/recipe-image/\(Self.validId22)"))
        XCTAssertFalse(
            RecipeImageURL.isUserPhoto(url),
            "SECURITY table: isUserPhoto(url:) must fail closed on a foreign host, mirroring id(from:)/sanitized(_:)."
        )
    }

    func test_isUserPhoto_pathTraversalURL_returnsFalse_securitySpec() throws {
        let url = try XCTUnwrap(URL(string: "https://\(Self.host)/v1/recipe-image/.."))
        XCTAssertFalse(
            RecipeImageURL.isUserPhoto(url),
            "SECURITY table: a traversal id must resolve isUserPhoto to false, not true."
        )
    }
}
