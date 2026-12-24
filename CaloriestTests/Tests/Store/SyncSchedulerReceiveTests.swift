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
                           "AC-14: a change the server refuses is undone, and the banner says which kind of change " +
                               "it was. Undone: \(kind.undone.rawValue).")
        }
    }

    func test_eachKindOfUndoneChange_hasItsOwnWords() {
        var words: Set<String> = []
        for kind in kinds {
            WriteFailureCenter.shared.dismiss()
            SyncScheduler().receive(SyncReport(stop: .finished, undone: [kind.undone]))
            words.insert(WriteFailureCenter.shared.current?.refusalMessage ?? "")
        }

        XCTAssertFalse(words.contains(""), "AC-14: every undone change raises a banner with words.")
        XCTAssertEqual(words.count, kinds.count, "AC-14: the banner says WHICH kind of change it was, so no two kinds share words.")
    }

    func test_reportWithoutUndoneChanges_raisesNoBanner() {
        for stop in [SyncStop.finished, .unavailable] + standstills {
            SyncScheduler().receive(SyncReport(stop: stop))

            XCTAssertNil(WriteFailureCenter.shared.current,
                         "AC-14: the banner is for a change that was undone; a run that undid nothing raises none. Stop: \(stop).")
        }
    }

    func test_undoneChange_raisesItsBanner_howeverTheRunStopped() {
        for stop in [SyncStop.unavailable] + standstills {
            WriteFailureCenter.shared.dismiss()

            SyncScheduler().receive(SyncReport(stop: stop, undone: [.weight]))

            XCTAssertEqual(WriteFailureCenter.shared.current, .weight,
                           "AC-14: an undone change is said also when the run did not finish. Stop: \(stop).")
        }
    }

    func test_severalUndoneChanges_raiseTheBannerOfOneOfThem() throws {
        SyncScheduler().receive(SyncReport(stop: .finished, undone: [.diary, .recipe]))

        let banner = try XCTUnwrap(WriteFailureCenter.shared.current, "AC-14: undone changes raise the banner.")
        XCTAssertTrue([WriteSubject.diary, .recipe].contains(banner),
                      "AC-14: the banner names a kind of change that was undone, not another one. Got \(banner.rawValue).")
    }

    func test_newScheduler_hasNoStandstill() {
        XCTAssertNil(SyncScheduler().standstill, "AC-17: a banner stands only after its standstill; a new scheduler has none.")
    }

    func test_426_standsStillWithTheUpdateBanner() {
        for oldest in [3, nil] as [Int?] {
            let scheduler = SyncScheduler()

            scheduler.receive(SyncReport(stop: .appTooOld(oldest: oldest)))

            XCTAssertEqual(scheduler.standstill?.message,
                           "Update Caloriest. This version can no longer save online. Your diary on this phone is kept.",
                           "AC-17, the banner of a 426, word for word.")
        }
    }

    func test_refusedWholeCopy_standsStillWithItsBanner() {
        let scheduler = SyncScheduler()

        scheduler.receive(SyncReport(stop: .copyRefused(reason: "too_large")))

        XCTAssertEqual(scheduler.standstill?.message,
                       "Your diary could not be put back on the server. Nothing on this phone is lost.",
                       "AC-17, the banner of a refused whole copy, word for word.")
    }

    func test_serverBehindThePhone_standsStillWithItsBanner() {
        let scheduler = SyncScheduler()

        scheduler.receive(SyncReport(stop: .serverBehind))

        XCTAssertEqual(scheduler.standstill?.message,
                       "The server is being repaired. Your changes are kept on this phone and will be sent later.",
                       "AC-17, the banner of a server behind the phone, word for word.")
    }

    func test_finishedRun_isNoStandstill() {
        let scheduler = SyncScheduler()

        scheduler.receive(SyncReport(stop: .finished))

        XCTAssertNil(scheduler.standstill, "AC-17: the banners are for the three standstills; a run that finished has none.")
    }

    func test_serverThatCannotBeReached_isNoStandstill() {
        let scheduler = SyncScheduler()

        scheduler.receive(SyncReport(stop: .unavailable))

        XCTAssertNil(scheduler.standstill,
                     "AC-8: without network the app works on and sends later by itself; that is not one of the standstills of AC-17.")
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
                           "AC-17: the app keeps working on its copy without syncing until the next start, so the " +
                               "banner stays. Stop: \(stop).")
        }
    }

    func test_standstillWithAnUndoneChange_showsBoth() {
        let scheduler = SyncScheduler()

        scheduler.receive(SyncReport(stop: .serverBehind, undone: [.plan]))

        XCTAssertEqual(scheduler.standstill, .serverBehind, "AC-17: the standstill has its banner.")
        XCTAssertEqual(WriteFailureCenter.shared.current, .plan, "AC-14: the undone change is said as well.")
    }

    func test_sessionEndedByTheServer_isReportedAsSuch_andIsNoStandstill() async throws {
        let scheduler = SyncScheduler()

        let events = try await sessionEvents(
            afterEachTwice: [SyncReport(stop: .signInNeeded)],
            by: scheduler,
            waitingForOne: true
        )

        XCTAssertFalse(events.isEmpty,
                       "AC-15: a sync that finds the session ended must say so, or Welcome never appears. The report " +
                           "was received twice, because the app that hosts the tests listens too and may take one event.")
        XCTAssertEqual(Set(events.map(\.notice)),
                       ["You were signed out. Your diary on this phone is kept: sign in again to continue."],
                       "AC-15: the session the server ended keeps the copy and shows this notice, never the one of AC-16.")
        XCTAssertNil(scheduler.standstill, "AC-15 leads to Welcome; it is not one of the three standstills of AC-17.")
        XCTAssertNil(WriteFailureCenter.shared.current, "AC-15: no change was undone, so there is no banner about one.")
    }

    func test_replacedAccount_isReportedAsGone_andIsNoStandstill() async throws {
        let scheduler = SyncScheduler()

        let events = try await sessionEvents(
            afterEachTwice: [SyncReport(stop: .accountDeleted)],
            by: scheduler,
            waitingForOne: true
        )

        XCTAssertFalse(events.isEmpty,
                       "AC-16: a sync that hears 410 must say so, or the copy is never erased. The report was received " +
                           "twice, because the app that hosts the tests listens too and may take one event.")
        XCTAssertEqual(Set(events.map(\.notice)), ["Your account was replaced or deleted, sign in again."],
                       "AC-16: an account that is gone erases the copy and shows this notice, never the one of AC-15.")
        XCTAssertNil(scheduler.standstill, "AC-16 leads to Welcome; it is not one of the three standstills of AC-17.")
    }

    func test_otherStops_endNoSession() async throws {
        let stops = [SyncStop.finished, .unavailable] + standstills

        let events = try await sessionEvents(
            afterEachTwice: stops.map { SyncReport(stop: $0, undone: [.diary]) },
            by: SyncScheduler(),
            waitingForOne: false
        )

        XCTAssertEqual(events, [],
                       "AC-17: at a standstill the app keeps working on its copy; AC-8: so it does without network. " +
                           "Only a 401 and a 410 show Welcome (AC-15, AC-16).")
    }
}
