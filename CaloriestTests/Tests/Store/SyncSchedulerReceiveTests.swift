import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class SyncSchedulerReceiveTests: BaseTestCase {

    private var bannerBefore: WriteSubject?

    private let kinds: [(undone: ChangeSubject, banner: WriteSubject)] = [
        (.diary, .diary),
        (.product, .product),
        (.recipe, .recipe),
        (.weight, .weight),
        (.measurements, .measurements),
        (.dailyTarget, .dailyTarget),
        (.plan, .plan),
        (.profile, .profile)
    ]

    private let standstills: [SyncStop] = [.appTooOld(oldest: 3), .copyRefused(reason: "refused"), .serverBehind]

    override func setUp() {
        super.setUp()
        bannerBefore = WriteFailureCenter.shared.current
        WriteFailureCenter.shared.dismiss()
    }

    override func tearDown() {
        if let bannerBefore {
            WriteFailureCenter.shared.report(bannerBefore)
        } else {
            WriteFailureCenter.shared.dismiss()
        }
        super.tearDown()
    }

    private func sessionEvents(
        afterEachTwice reports: [SyncReport],
        by scheduler: SyncScheduler,
        waitingForOne: Bool
    ) async throws -> [SessionEnd] {
        try SessionEventsEar.skipWhenTheHostAppIsSignedIn()
        let mark = await SessionEventsEar.open()
        for report in reports {
            scheduler.receive(report)
            scheduler.receive(report)
        }
        return await SessionEventsEar.events(since: mark, waitingForOne: waitingForOne)
    }

    func test_undoneChange_raisesTheBannerOfItsKind() {
        for kind in kinds {
            WriteFailureCenter.shared.dismiss()

            SyncScheduler().receive(SyncReport(stop: .finished, undone: [kind.undone]))

            XCTAssertEqual(WriteFailureCenter.shared.current, kind.banner,
                           "A change the server refuses is undone, and the banner says which kind of change it was. " +
                               "Undone: \(kind.undone.rawValue).")
        }
    }

    func test_appThatIsTooOld_asksToUpdateIt() {
        for oldest in [3, nil] as [Int?] {
            let scheduler = SyncScheduler()

            scheduler.receive(SyncReport(stop: .appTooOld(oldest: oldest)))

            XCTAssertEqual(scheduler.standstill?.message,
                           "Update Caloriest. This version can no longer save online. Your diary on this phone is kept.",
                           "The banner of a 426, word for word.")
        }
    }

    func test_standstill_staysUntilTheNextStart() {
        for stop in standstills {
            let scheduler = SyncScheduler()
            scheduler.receive(SyncReport(stop: stop))
            let banner = scheduler.standstill
            XCTAssertNotNil(banner, "The fixture of this test: a standstill. Stop: \(stop).")

            scheduler.receive(SyncReport(stop: .unavailable))
            scheduler.receive(SyncReport(stop: .finished))

            XCTAssertEqual(scheduler.standstill, banner,
                           "The app keeps working on its copy without syncing until the next start, so the banner " +
                               "stays. Stop: \(stop).")
        }
    }

    func test_sessionEndedByTheServer_isReportedAsSuch_andIsNoStandstill() async throws {
        let scheduler = SyncScheduler()

        let events = try await sessionEvents(
            afterEachTwice: [SyncReport(stop: .signInNeeded)],
            by: scheduler,
            waitingForOne: true
        )

        XCTAssertFalse(events.isEmpty,
                       "A sync that finds the session ended must say so, or Welcome never appears. The report was " +
                           "received twice, because the app that hosts the tests listens too and may take one event.")
        XCTAssertEqual(Set(events.map(\.notice)),
                       ["You were signed out. Your diary on this phone is kept: sign in again to continue."],
                       "The session the server ended keeps the copy and shows this notice, never the one of an account that is gone.")
        XCTAssertNil(scheduler.standstill, "An ended session leads to Welcome; it is not one of the three standstills.")
        XCTAssertNil(WriteFailureCenter.shared.current, "No change was undone, so there is no banner about one.")
    }

    func test_replacedAccount_isReportedAsGone_andIsNoStandstill() async throws {
        let scheduler = SyncScheduler()

        let events = try await sessionEvents(
            afterEachTwice: [SyncReport(stop: .accountDeleted)],
            by: scheduler,
            waitingForOne: true
        )

        XCTAssertFalse(events.isEmpty,
                       "A sync that hears 410 must say so, or the copy is never erased. The report was received " +
                           "twice, because the app that hosts the tests listens too and may take one event.")
        XCTAssertEqual(Set(events.map(\.notice)), ["Your account was replaced or deleted, sign in again."],
                       "An account that is gone erases the copy and shows this notice, never the one of an ended " +
                           "session.")
        XCTAssertNil(scheduler.standstill, "An account that is gone leads to Welcome; it is not one of the three " +
                                               "standstills.")
    }

    func test_otherStops_endNoSession() async throws {
        let stops = [SyncStop.finished, .unavailable] + standstills

        let events = try await sessionEvents(
            afterEachTwice: stops.map { SyncReport(stop: $0, undone: [.diary]) },
            by: SyncScheduler(),
            waitingForOne: false
        )

        XCTAssertEqual(events, [],
                       "At a standstill the app keeps working on its copy, and so it does without network. Only a " +
                           "401 and a 410 show Welcome.")
    }
}
