import XCTest
@testable import Caloriest

@MainActor
final class SearchThrottleTests: BaseTestCase {

    func test_reserve_grantsUpToLimit_perSchema7_6() async {
        let throttle = SearchThrottle(limit: 10, window: 60)
        for index in 0..<10 {
            let granted = await throttle.reserve()
            XCTAssertTrue(granted,
                          "CLAUDE.md §7.6: OFF per-IP rate limit — 'Per-IP rate limits per the May-2026 docs: " +
                              "15 product-reads/min, 10 search/min'. " +
                              "Reservation #\(index + 1) of 10 must be granted within the 60s window. " +
                              "Spec source: CLAUDE.md §7.6 + caloriest-alamofire §5.")
        }
    }

    func test_reserve_eleventhCallWithinWindow_denied_perSchema7_6() async {
        let throttle = SearchThrottle(limit: 10, window: 60)
        for _ in 0..<10 {
            _ = await throttle.reserve()
        }
        let eleventh = await throttle.reserve()
        XCTAssertFalse(eleventh,
                       "CLAUDE.md §7.6: 10 search/min IP cap — the 11th reservation within the 60s window must be denied. " +
                           "Spec source: 'On HTTP 429 / 503 (per-IP or global), Alamofire surfaces it … " +
                           "map to an inline toast' (CLAUDE.md §7.2.5); the pre-flight throttle gates BEFORE " +
                           "the request leaves the client (caloriest-alamofire §5).")
    }

    func test_remaining_initial_equalsLimit_perSchema7_6() async {
        let throttle = SearchThrottle(limit: 10, window: 60)
        let remaining = await throttle.remaining()
        XCTAssertEqual(remaining, 10,
                       "CLAUDE.md §7.6: 10 search/min cap — a fresh throttle reports 10 remaining reservations. " +
                           "Spec source: SearchThrottle is initialised with `limit: 10, window: 60` per OpenFoodFactsClient.init() " +
                           "to match OFF's 10-search/min per-IP rate limit.")
    }

    func test_remaining_afterThreeReserves_equalsSeven_perSchema7_6() async {
        let throttle = SearchThrottle(limit: 10, window: 60)
        for _ in 0..<3 {
            _ = await throttle.reserve()
        }
        let remaining = await throttle.remaining()
        XCTAssertEqual(remaining, 7,
                       "CLAUDE.md §7.6: after 3 grants, remaining = limit (10) − count (3) = 7. " +
                           "Spec source: SearchThrottle.remaining() formula 'max(0, limit - stamps.count)' " +
                           "(Caloriest/Networking/SearchThrottle.swift:35).")
    }

    func test_reserve_zeroLimit_alwaysDenies_edgeCase() async {
        let throttle = SearchThrottle(limit: 0, window: 60)
        let granted = await throttle.reserve()
        XCTAssertFalse(granted,
                       "Edge case: SearchThrottle(limit: 0) denies every reservation. " +
                           "Spec source: 'stamps.count < limit' (Caloriest/Networking/SearchThrottle.swift:20) — " +
                           "with limit=0, 0 < 0 is false, so the guard never passes. " +
                           "Used by OpenFoodFactsClientTests.test_search_throttleExhausted_throwsRateLimited " +
                           "to gate the pre-flight without firing a request.")
    }

    func test_reserve_slidingWindow_stampsExpire_perSchema7_6() async throws {
        let throttle = SearchThrottle(limit: 2, window: 0.2)
        let first = await throttle.reserve()
        let second = await throttle.reserve()
        let third = await throttle.reserve()
        XCTAssertTrue(first, "Pre-condition: first reservation granted")
        XCTAssertTrue(second, "Pre-condition: second reservation granted (window not yet full)")
        XCTAssertFalse(third, "Pre-condition: third reservation denied (limit reached)")

        try await Task.sleep(for: .milliseconds(300))

        let fourth = await throttle.reserve()
        XCTAssertTrue(fourth,
                      "CLAUDE.md §7.6: sliding window — once 200 ms have elapsed past the earlier stamps, they expire " +
                          "via 'stamps = stamps.filter { now.timeIntervalSince($0) < window }' " +
                          "(Caloriest/Networking/SearchThrottle.swift:19), so a fresh reservation is granted. " +
                          "Window=0.2s + 0.3s sleep covers CI timer jitter.")
    }
}
