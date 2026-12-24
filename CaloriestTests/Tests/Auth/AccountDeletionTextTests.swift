import XCTest
@testable import Caloriest

@MainActor
final class AccountDeletionTextTests: BaseTestCase {

    func test_anotherAppleAccount_saysNothingWasDeleted() {
        XCTAssertEqual(AccountDeletionError.anotherAccount.message, "That is a different Apple account, so nothing was deleted.",
                       "AC-20, word for word.")
    }

    func test_offline_showsTodaysMessage() {
        XCTAssertEqual(AccountDeletionError.offline.message,
                       "You're offline, so nothing was deleted. Connect to the internet and try again.",
                       "AC-20: 'Offline and \"unfinished\" show today's messages.' This is the text of the shipped app.")
    }

    func test_serverThatDoesNotAnswer_saysNothingWasDeleted() {
        XCTAssertEqual(AccountDeletionError.notDeleted.message,
                       "Your account isn't deleted yet. Check your connection and try again.",
                       "AC-20 (plan, revised 2026-12-23): the server deletes all or nothing, so the text no longer " +
                           "says that some data may already be gone.")
    }
}
