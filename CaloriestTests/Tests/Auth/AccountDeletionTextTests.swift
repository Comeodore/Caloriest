import XCTest
@testable import Caloriest

@MainActor
final class AccountDeletionTextTests: BaseTestCase {

    func test_offline_showsTodaysMessage() {
        XCTAssertEqual(AccountDeletionError.offline.message,
                       "You're offline, so nothing was deleted. Connect to the internet and try again.",
                       "AC-20: 'Offline and \"unfinished\" show today's messages.' This is the text of the shipped app.")
    }
}
