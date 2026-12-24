import XCTest
@testable import Caloriest

@MainActor
final class StandstillTests: BaseTestCase {

    func test_appTooOld_asksToUpdate() {
        XCTAssertEqual(Standstill.appTooOld.message,
                       "Update Caloriest. This version can no longer save online. Your diary on this phone is kept.",
                       "AC-17, the banner of a 426, word for word.")
    }

    func test_refusedWholeCopy_saysNothingIsLost() {
        XCTAssertEqual(Standstill.copyRefused.message,
                       "Your diary could not be put back on the server. Nothing on this phone is lost.",
                       "AC-17, the banner of a refused whole copy, word for word.")
    }

    func test_serverBehindThePhone_saysChangesAreKept() {
        XCTAssertEqual(Standstill.serverBehind.message,
                       "The server is being repaired. Your changes are kept on this phone and will be sent later.",
                       "AC-17, the banner of a server behind the phone, word for word.")
    }

    func test_eachStandstill_hasItsOwnBanner() {
        let banners = [Standstill.appTooOld, .copyRefused, .serverBehind].map(\.message)

        XCTAssertEqual(Set(banners).count, 3, "AC-17: each standstill has its own banner.")
    }
}
