@testable import Caloriest
import XCTest

@MainActor
final class ReservedUsernamesTests: BaseTestCase {

    private let reservedInRulesFile: Set<String> = [
        "admin", "support", "help", "caloriest", "me",
        "system", "team", "root", "owner", "official",
        "staff", "about", "privacy", "terms", "app",
        "api", "www", "mail", "contact", "info",
        "security", "test", "null", "undefined", "true",
        "false", "moderator", "bot", "service",
        "anonymous", "deleted", "owner_"
    ]

    func test_set_matchesRulesFile_exactlyThirtytwoEntries() {
        XCTAssertEqual(ReservedUsernames.set.count, 32)
        XCTAssertEqual(reservedInRulesFile.count, 32)
    }

    func test_set_mirrorsFirestoreRulesFile_noDivergence() {
        XCTAssertEqual(ReservedUsernames.set, reservedInRulesFile)
    }

    func test_contains_admin_returnsTrue() {
        XCTAssertTrue(ReservedUsernames.contains("admin"))
    }

    func test_contains_support_returnsTrue() {
        XCTAssertTrue(ReservedUsernames.contains("support"))
    }

    func test_contains_caloriest_returnsTrue() {
        XCTAssertTrue(ReservedUsernames.contains("caloriest"))
    }

    func test_contains_me_returnsTrue() {
        XCTAssertTrue(ReservedUsernames.contains("me"))
    }

    func test_contains_ownerUnderscore_returnsTrue() {
        XCTAssertTrue(ReservedUsernames.contains("owner_"))
    }

    func test_contains_regularUsername_returnsFalse() {
        XCTAssertFalse(ReservedUsernames.contains("john_doe"))
        XCTAssertFalse(ReservedUsernames.contains("alice99"))
        XCTAssertFalse(ReservedUsernames.contains("caloriest_user"))
    }

    func test_contains_isCaseInsensitive() {
        XCTAssertTrue(ReservedUsernames.contains("Admin"))
        XCTAssertTrue(ReservedUsernames.contains("ADMIN"))
        XCTAssertTrue(ReservedUsernames.contains("Admin"))
    }

    func test_set_containsAllRuleFileEntries_noEntryMissing() {
        for entry in reservedInRulesFile {
            XCTAssertTrue(ReservedUsernames.set.contains(entry), "Missing reserved name: \(entry)")
        }
    }

    func test_set_hasNoExtraEntriesNotInRulesFile() {
        for entry in ReservedUsernames.set {
            XCTAssertTrue(reservedInRulesFile.contains(entry), "Extra reserved name not in rules file: \(entry)")
        }
    }
}
