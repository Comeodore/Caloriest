import CaloriestShared
import XCTest
@testable import Caloriest

@MainActor
final class SearchViewModelTests: BaseTestCase {

    func test_init_defaultState_typedEmpty_searchedFalse_tabLibrary() {
        let vm = SearchViewModel()
        XCTAssertEqual(vm.typed, "",
                       "CLAUDE.md §7.2.1: typed starts empty — no pre-filled query")
        XCTAssertEqual(vm.committedQuery, "",
                       "CLAUDE.md §7.2.1: committedQuery starts empty — no search has been submitted yet")
        XCTAssertFalse(vm.searched,
                       "CLAUDE.md §7.2.1: searched starts false — 'has the user tapped Search at least once'")
        XCTAssertEqual(vm.tab, .library,
                       "CLAUDE.md §7.2.1: tab defaults to .library")
        XCTAssertTrue(vm.offResults.isEmpty,
                      "CLAUDE.md §7.2.1: offResults starts empty — no OFF query has fired yet")
        XCTAssertFalse(vm.offLoading,
                       "CLAUDE.md §7.2.1: offLoading starts false — no in-flight request")
        XCTAssertNil(vm.offError,
                     "CLAUDE.md §7.2.1: offError starts nil")
    }

    func test_typedSetting_doesNotFlipSearched_perSchema7_2_1_searchOnlyOnTap() async throws {
        let vm = SearchViewModel()

        vm.typed = "milk"

        try await Task.sleep(for: .milliseconds(200))

        XCTAssertFalse(vm.searched,
                       "CLAUDE.md §7.2.1: 'Search-only-on-tap is non-negotiable. OFF search-as-you-type locks the device'; " +
                           "setting typed does NOT flip searched=true — only explicit runSearch(client:) does. " +
                           "Spec contract: the OFF client is parameter-injected via runSearch(client:), so the VM cannot fire " +
                           "a network call from typed.didSet by construction; this test verifies the observable state contract.")
        XCTAssertTrue(vm.offResults.isEmpty,
                      "CLAUDE.md §7.2.1: offResults stays empty until runSearch is explicitly called")
        XCTAssertFalse(vm.offLoading,
                       "CLAUDE.md §7.2.1: offLoading stays false until runSearch is explicitly called")
    }

    func test_runSearch_emptyQuery_doesNotCallClient_perSchema7_2_1() {
        let mock = MockOpenFoodFactsClient()
        let vm = SearchViewModel()
        vm.typed = "   "

        vm.runSearch(client: mock)

        XCTAssertEqual(mock.searchCallCount, 0,
                       "CLAUDE.md §7.2.1 / §7.2.5: 'guard non-empty trimmed query' — " +
                           "whitespace-only typed does not call client.search")
        XCTAssertFalse(vm.searched,
                       "CLAUDE.md §7.2.1: searched must remain false when runSearch is a no-op due to empty query")
    }

    func test_runSearch_setsSearchedTrueAndOffLoading_beforeClientReturns() {
        let mock = MockOpenFoodFactsClient()
        mock.searchHandler = { _, _ in
            try await Task.sleep(for: .milliseconds(300))
            return try MockOpenFoodFactsClient.emptyResponse()
        }
        let vm = SearchViewModel()
        vm.typed = "apple"

        vm.runSearch(client: mock)

        XCTAssertTrue(vm.searched,
                      "CLAUDE.md §7.2.1: searched flips true synchronously when runSearch fires (before client returns)")
        XCTAssertTrue(vm.offLoading,
                      "CLAUDE.md §7.2.1: offLoading flips true synchronously when runSearch fires")
        XCTAssertEqual(vm.committedQuery, "apple",
                       "CLAUDE.md §7.2.1: committedQuery captures the trimmed query at runSearch time")
    }

    func test_runSearch_callsClientOnce_andPopulatesOffResults() async throws {
        let mock = MockOpenFoodFactsClient()
        let product = try MockOpenFoodFactsClient.makeProduct(name: "Whole Milk", kcal: 61)
        mock.searchHandler = { _, _ in
            try MockOpenFoodFactsClient.responseWithProducts([product])
        }
        let vm = SearchViewModel()
        vm.typed = "milk"

        vm.runSearch(client: mock)

        await pollUntil(timeout: 2.0) { !vm.offLoading }

        XCTAssertEqual(mock.searchCallCount, 1,
                       "CLAUDE.md §7.2.1: runSearch fires exactly one search call for one tap")
        XCTAssertEqual(mock.searchLastQuery, "milk",
                       "CLAUDE.md §7.2.5: client.search(query:) receives the trimmed typed value")
        XCTAssertEqual(mock.searchLastPageSize, 20,
                       "CLAUDE.md §7.2.5: 'v1 stops at page_size=20'")
        XCTAssertEqual(vm.offResults.count, 1,
                       "CLAUDE.md §7.2.1: offResults populated from response.products")
        XCTAssertFalse(vm.offLoading,
                       "CLAUDE.md §7.2.1: offLoading clears after client returns")
    }

    func test_runSearch_throwsRateLimited_populatesOffError_perSchema7_2_5() async {
        let mock = MockOpenFoodFactsClient()
        mock.searchHandler = { _, _ in throw OFFError.rateLimited }
        let vm = SearchViewModel()
        vm.typed = "banana"

        vm.runSearch(client: mock)

        await pollUntil(timeout: 2.0) { vm.offError != nil }

        if case .rateLimited = vm.offError {
        } else {
            XCTFail("CLAUDE.md §7.2.5: 'on HTTP 429/503 … map to inline toast'; " +
                "expected OFFError.rateLimited but got \(String(describing: vm.offError))")
        }
        XCTAssertFalse(vm.offLoading,
                       "CLAUDE.md §7.2.1: offLoading clears when client throws")
        XCTAssertTrue(vm.offResults.isEmpty,
                      "CLAUDE.md §7.2.1: offResults cleared on error")
    }

    func test_runSearch_throwsTransportError_populatesOffError() async {
        let mock = MockOpenFoodFactsClient()
        mock.searchHandler = { _, _ in throw OFFError.transport(message: "network failure") }
        let vm = SearchViewModel()
        vm.typed = "coffee"

        vm.runSearch(client: mock)

        await pollUntil(timeout: 2.0) { vm.offError != nil }

        if case .transport = vm.offError {
        } else {
            XCTFail("CLAUDE.md §7.2.1: OFFError.transport populates offError; " +
                "expected .transport but got \(String(describing: vm.offError))")
        }
    }

    func test_runSearch_throwsCancellation_doesNotPopulateOffError_perSchema7_2_1_silentPropagation() async throws {
        let mock = MockOpenFoodFactsClient()
        mock.searchHandler = { _, _ in throw CancellationError() }
        let vm = SearchViewModel()
        vm.typed = "orange"

        vm.runSearch(client: mock)

        try await Task.sleep(for: .milliseconds(200))

        XCTAssertNil(vm.offError,
                     "CLAUDE.md §7.2.1: 'Let CancellationError propagate silently — it just means the user retyped'; " +
                         "CancellationError must NOT set offError")
    }

    func test_runSearch_secondCallSupersedesFirst_perSchema7_2_1_cancellation() async throws {
        let mock = MockOpenFoodFactsClient()
        var callNumber = 0
        mock.searchHandler = { _, _ in
            callNumber += 1
            let current = callNumber
            if current == 1 {
                try await Task.sleep(for: .milliseconds(300))
            }
            if current == 2 {
                return try MockOpenFoodFactsClient.responseWithProducts([
                    MockOpenFoodFactsClient.makeProduct(name: "Result Two", kcal: 100)
                ])
            }
            return try MockOpenFoodFactsClient.emptyResponse()
        }

        let vm = SearchViewModel()
        vm.typed = "query_one"
        vm.runSearch(client: mock)

        try await Task.sleep(for: .milliseconds(50))

        vm.typed = "query_two"
        vm.runSearch(client: mock)

        await pollUntil(timeout: 2.0) { !vm.offLoading }

        XCTAssertEqual(vm.offResults.count, 1,
                       "CLAUDE.md §7.2.1: second runSearch cancels first in-flight task; " +
                           "only the second result lands in offResults")
        XCTAssertEqual(vm.offResults.first?.productName, "Result Two",
                       "CLAUDE.md §7.2.1: offResults from second call, not the cancelled first call")
        XCTAssertEqual(vm.committedQuery, "query_two",
                       "CLAUDE.md §7.2.1: committedQuery reflects the last submitted query")
    }

    func test_clear_resetsTypedSearchedOffResults_keepsCommittedQuery_perSchema7_2_1() async {
        let mock = MockOpenFoodFactsClient()
        mock.searchHandler = { _, _ in
            try MockOpenFoodFactsClient.responseWithProducts([
                MockOpenFoodFactsClient.makeProduct(name: "Oat Milk", kcal: 40)
            ])
        }
        let vm = SearchViewModel()
        vm.typed = "oat"
        vm.runSearch(client: mock)

        await pollUntil(timeout: 2.0) { !vm.offLoading }

        XCTAssertFalse(vm.offResults.isEmpty, "Pre-condition: offResults has content before clear")
        XCTAssertEqual(vm.committedQuery, "oat", "Pre-condition: committedQuery is set before clear")

        vm.clear()

        XCTAssertEqual(vm.typed, "",
                       "CLAUDE.md §7.2.1: 'x clear button: resets typed=\"\"'")
        XCTAssertFalse(vm.searched,
                       "CLAUDE.md §7.2.1: 'clear: searched = false'")
        XCTAssertTrue(vm.offResults.isEmpty,
                      "CLAUDE.md §7.2.1: 'clear: offResults = []'")
        XCTAssertEqual(vm.committedQuery, "oat",
                       "CLAUDE.md §7.2.1: 'Keep committedQuery so what did I just search is still recoverable'; " +
                           "committedQuery is NOT reset by clear()")
    }

    func test_tabSwitch_doesNotClearOffResults_perSchema7_2_1() async {
        let mock = MockOpenFoodFactsClient()
        mock.searchHandler = { _, _ in
            try MockOpenFoodFactsClient.responseWithProducts([
                MockOpenFoodFactsClient.makeProduct(name: "Banana", kcal: 89)
            ])
        }
        let vm = SearchViewModel()
        vm.typed = "banana"
        vm.runSearch(client: mock)

        await pollUntil(timeout: 2.0) { !vm.offLoading }

        let resultsBefore = vm.offResults.count
        XCTAssertEqual(resultsBefore, 1, "Pre-condition: one OFF result present")

        vm.onTabChange(.recent)

        XCTAssertEqual(vm.offResults.count, resultsBefore,
                       "CLAUDE.md §7.2.1: 'OFF hits visually overlay the Library tab once searched==true; " +
                           "switching to Recent or Favorites hides them' — offResults array is NOT cleared on tab switch; " +
                           "visibility is controlled by the View layer, not the VM")
        XCTAssertEqual(vm.tab, .recent,
                       "CLAUDE.md §7.2.1: tab changes to .recent on onTabChange(.recent)")
        XCTAssertTrue(vm.searched,
                      "CLAUDE.md §7.2.1: searched remains true across tab switches")
    }

    func test_runSearch_setsCommittedQuery_evenBeforeClientReturns() {
        let mock = MockOpenFoodFactsClient()
        mock.searchHandler = { _, _ in
            try await Task.sleep(for: .milliseconds(500))
            return try MockOpenFoodFactsClient.emptyResponse()
        }
        let vm = SearchViewModel()
        vm.typed = "  mango  "

        vm.runSearch(client: mock)

        XCTAssertEqual(vm.committedQuery, "mango",
                       "CLAUDE.md §7.2.1: committedQuery = trimmed query set synchronously when runSearch fires; " +
                           "trimmed = 'mango' not '  mango  '")
    }

    func test_runSearch_clearsOffError_onNewSearch() async {
        let mock = MockOpenFoodFactsClient()
        mock.searchHandler = { _, _ in throw OFFError.offline }
        let vm = SearchViewModel()
        vm.typed = "tea"
        vm.runSearch(client: mock)

        await pollUntil(timeout: 2.0) { vm.offError != nil }
        XCTAssertNotNil(vm.offError, "Pre-condition: offError is set after first failing search")

        mock.searchHandler = { _, _ in try MockOpenFoodFactsClient.emptyResponse() }
        vm.typed = "tea2"
        vm.runSearch(client: mock)

        XCTAssertNil(vm.offError,
                     "CLAUDE.md §7.2.1: 'offError = nil' at the start of runSearch — " +
                         "a new search clears the previous error synchronously")
    }
}
