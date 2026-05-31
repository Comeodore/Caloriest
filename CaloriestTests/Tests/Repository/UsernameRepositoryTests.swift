import XCTest
@testable import Caloriest

@MainActor
final class UsernameRepositoryTests: FirestoreTestCase {

    private var repo: UsernameRepository {
        UsernameRepository(db: testFirestore)
    }

    func test_addClaimOperations_throwsInvalidFormat_forNonRegexMatchingUsername_perSchema5_3() {
        let batch = testFirestore.batch()
        let invalidCandidates = [
            "1abc",
            "Bob",
            "ab",
            "abcdefghijklmnopqrstuvwxyz",
            "_alice",
            "name with spaces",
            "user!"
        ]

        for candidate in invalidCandidates {
            do {
                try repo.addClaimOperations(to: batch, username: candidate, uid: "test-uid", displayName: nil)
                XCTFail("CLAUDE.md §5.3: 'Regex ^[a-z][a-z0-9_]{2,19}$. Input is lowercased and [^a-z0-9_] stripped, " +
                    "capped at 20.' — addClaimOperations must reject candidate '\(candidate)' which fails the regex. " +
                    "Spec source: UsernameRepository.addClaimOperations guard `UsernameValidator.isWellFormed(username) " +
                    "else { throw UsernameError.invalidFormat }`.")
            } catch UsernameError.invalidFormat {
            } catch {
                XCTFail("CLAUDE.md §5.3: expected UsernameError.invalidFormat for '\(candidate)', got \(error)")
            }
        }
    }

    func test_addClaimOperations_throwsReserved_forReservedUsername_perSchema8() {
        let batch = testFirestore.batch()

        do {
            try repo.addClaimOperations(to: batch, username: "admin", uid: "test-uid", displayName: nil)
            XCTFail("CLAUDE.md §8: 'Reserved usernames live in the rules file, mirrored in ReservedUsernames.swift' — " +
                "'admin' is in the 32-entry reserved set (Caloriest/Domain/ReservedUsernames.swift). " +
                "addClaimOperations must reject before issuing batch.setData. " +
                "Spec source: UsernameRepository.addClaimOperations guard " +
                "`!ReservedUsernames.contains(username) else { throw UsernameError.reserved }`.")
        } catch UsernameError.reserved {
        } catch {
            XCTFail("CLAUDE.md §8: expected UsernameError.reserved for 'admin', got \(error)")
        }
    }

    func test_addClaimOperations_acceptsValidUnreservedUsername_doesNotThrow_perSchema5_3() {
        let batch = testFirestore.batch()

        XCTAssertNoThrow(
            try repo.addClaimOperations(to: batch, username: "alice_test", uid: "test-uid", displayName: "Alice"),
            "CLAUDE.md §5.3: 'alice_test' is well-formed (starts with [a-z], length 10, only [a-z0-9_]) and not in " +
                "ReservedUsernames.set — addClaimOperations must NOT throw. The subsequent batch.commit at the " +
                "ProfileRepository.commitOnboarding level is what actually races on usernames/{name} creation; " +
                "the local validation here is purely format + reserved-list gate."
        )
    }
}
