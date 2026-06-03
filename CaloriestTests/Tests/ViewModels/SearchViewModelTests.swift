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
        XCTAssertTrue(vm.remoteResults.isEmpty,
                      "CLAUDE.md §7.2.1: remoteResults starts empty — no proxy query has fired yet")
        XCTAssertFalse(vm.searchLoading,
                       "CLAUDE.md §7.2.1: searchLoading starts false — no in-flight request")
        XCTAssertNil(vm.searchError,
                     "CLAUDE.md §7.2.1: searchError starts nil")
    }

    func test_typedSetting_doesNotFlipSearched_perSchema7_2_1_searchOnlyOnTap() async throws {
        let vm = SearchViewModel()
        vm.typed = "milk"
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertFalse(vm.searched,
                       "CLAUDE.md §7.2.1: 'Search-only-on-tap is non-negotiable.' " +
                           "Setting typed must NOT flip searched — only explicit runSearch(client:) does.")
        XCTAssertTrue(vm.remoteResults.isEmpty,
                      "CLAUDE.md §7.2.1: remoteResults stays empty until runSearch is explicitly called")
        XCTAssertFalse(vm.searchLoading,
                       "CLAUDE.md §7.2.1: searchLoading stays false until runSearch is explicitly called")
    }

    func test_runSearch_emptyQuery_doesNotCallClient_perSchema7_2_1() {
        let mock = MockFoodSearchClient()
        let vm = SearchViewModel()
        vm.typed = "   "
        vm.runSearch(client: mock)
        XCTAssertEqual(mock.searchCallCount, 0,
                       "CLAUDE.md §7.2.1: 'guard non-empty trimmed query' — whitespace-only typed must not call client.search")
        XCTAssertFalse(vm.searched,
                       "CLAUDE.md §7.2.1: searched must remain false when runSearch is a no-op due to empty query")
    }

    func test_runSearch_setsSearchedTrueAndSearchLoading_beforeClientReturns() {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in
            try await Task.sleep(for: .milliseconds(300))
            return []
        }
        let vm = SearchViewModel()
        vm.typed = "apple"
        vm.runSearch(client: mock)
        XCTAssertTrue(vm.searched,
                      "CLAUDE.md §7.2.1: searched flips true synchronously when runSearch fires (before client returns)")
        XCTAssertTrue(vm.searchLoading,
                      "CLAUDE.md §7.2.1: searchLoading flips true synchronously when runSearch fires")
        XCTAssertEqual(vm.committedQuery, "apple",
                       "CLAUDE.md §7.2.1: committedQuery captures the trimmed query at runSearch time")
    }

    func test_runSearch_callsClientOnce_andPopulatesRemoteResults() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in
            [MockFoodSearchClient.makeHit(slug: "whole-milk", name: "Whole Milk", kcal100: 61)]
        }
        let vm = SearchViewModel()
        vm.typed = "milk"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }
        XCTAssertEqual(mock.searchCallCount, 1,
                       "CLAUDE.md §7.2.1: runSearch fires exactly one search call for one tap")
        XCTAssertEqual(mock.searchLastQuery, "milk",
                       "CLAUDE.md §7.2.5: client.search(query:page:) receives the trimmed typed value")
        XCTAssertEqual(mock.searchLastPage, 0,
                       "CLAUDE.md §7.2.5: page=0 per docs/decisions/food-data-source.md §Contract 'GET /v1/search?q=&page=0'")
        XCTAssertEqual(vm.remoteResults.count, 1,
                       "CLAUDE.md §7.2.1: remoteResults populated from proxy hits")
        XCTAssertFalse(vm.searchLoading,
                       "CLAUDE.md §7.2.1: searchLoading clears after client returns")
    }

    func test_runSearch_proxyOfflineError_setsSearchError_offline() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in throw FoodSearchError.offline }
        let vm = SearchViewModel()
        vm.typed = "banana"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { vm.searchError != nil }
        XCTAssertEqual(vm.searchError, .offline,
                       "CLAUDE.md §7.2.1: FoodSearchError.offline → SearchError.offline in the VM. " +
                           "Spec source: SearchError.init(_ source: FoodSearchError) { case .offline: self = .offline }")
        XCTAssertFalse(vm.searchLoading,
                       "CLAUDE.md §7.2.1: searchLoading clears when client throws")
        XCTAssertTrue(vm.remoteResults.isEmpty,
                      "CLAUDE.md §7.2.1: remoteResults cleared on error")
    }

    func test_runSearch_proxyUnavailableError_setsSearchError_unreachable() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in throw FoodSearchError.proxyUnavailable }
        let vm = SearchViewModel()
        vm.typed = "coffee"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { vm.searchError != nil }
        XCTAssertEqual(vm.searchError, .unreachable,
                       "CLAUDE.md §7.2.1: FoodSearchError.proxyUnavailable → SearchError.unreachable. " +
                           "Spec source: 'case .proxyUnavailable: self = .unreachable' in SearchError.init")
    }

    func test_runSearch_malformedError_setsSearchError_generic() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in throw FoodSearchError.malformed }
        let vm = SearchViewModel()
        vm.typed = "tea"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { vm.searchError != nil }
        XCTAssertEqual(vm.searchError, .generic,
                       "CLAUDE.md §7.2.1: FoodSearchError.malformed → SearchError.generic. " +
                           "Spec source: 'case .malformed, .unknown: self = .generic'")
    }

    func test_runSearch_throwsCancellation_doesNotPopulateSearchError_perSchema7_2_1() async throws {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in throw CancellationError() }
        let vm = SearchViewModel()
        vm.typed = "orange"
        vm.runSearch(client: mock)
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertNil(vm.searchError,
                     "CLAUDE.md §7.2.1: 'Let CancellationError propagate silently — it just means the user retyped'. " +
                         "CancellationError must NOT set searchError.")
    }

    func test_runSearch_secondCallSupersedesFirst_perSchema7_2_1() async throws {
        let mock = MockFoodSearchClient()
        var callNumber = 0
        mock.searchHandler = { _, _ in
            callNumber += 1
            let current = callNumber
            if current == 1 {
                try await Task.sleep(for: .milliseconds(300))
            }
            if current == 2 {
                return [MockFoodSearchClient.makeHit(slug: "result-two", name: "Result Two")]
            }
            return []
        }
        let vm = SearchViewModel()
        vm.typed = "query_one"
        vm.runSearch(client: mock)
        try await Task.sleep(for: .milliseconds(50))
        vm.typed = "query_two"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }
        XCTAssertEqual(vm.remoteResults.count, 1,
                       "CLAUDE.md §7.2.1: second runSearch cancels first in-flight task; only the second result lands")
        XCTAssertEqual(vm.remoteResults.first?.name, "Result Two",
                       "CLAUDE.md §7.2.1: remoteResults from second call, not the cancelled first call")
        XCTAssertEqual(vm.committedQuery, "query_two",
                       "CLAUDE.md §7.2.1: committedQuery reflects the last submitted query")
    }

    func test_clear_resetsTypedSearchedRemoteResults_keepsCommittedQuery_perSchema7_2_1() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in
            [MockFoodSearchClient.makeHit(slug: "oat-milk", name: "Oat Milk", kcal100: 40)]
        }
        let vm = SearchViewModel()
        vm.typed = "oat"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }
        XCTAssertFalse(vm.remoteResults.isEmpty, "Pre-condition: remoteResults has content before clear")
        XCTAssertEqual(vm.committedQuery, "oat", "Pre-condition: committedQuery is set before clear")

        vm.clear()

        XCTAssertEqual(vm.typed, "",
                       "CLAUDE.md §7.2.1: 'x clear button: resets typed=\"\"'")
        XCTAssertFalse(vm.searched,
                       "CLAUDE.md §7.2.1: 'clear: searched = false'")
        XCTAssertTrue(vm.remoteResults.isEmpty,
                      "CLAUDE.md §7.2.1: 'clear: remoteResults = []'")
        XCTAssertEqual(vm.committedQuery, "oat",
                       "CLAUDE.md §7.2.1: 'Keep committedQuery so what did I just search is still recoverable'; " +
                           "committedQuery is NOT reset by clear()")
    }

    func test_tabSwitch_doesNotClearRemoteResults_perSchema7_2_1() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in
            [MockFoodSearchClient.makeHit(slug: "banana", name: "Banana", kcal100: 89)]
        }
        let vm = SearchViewModel()
        vm.typed = "banana"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }

        XCTAssertEqual(vm.remoteResults.count, 1, "Pre-condition: one remote result present")
        vm.onTabChange(.recent)
        XCTAssertEqual(vm.remoteResults.count, 1,
                       "CLAUDE.md §7.2.1: 'Remote hits visually overlay the Library tab once searched==true; " +
                           "switching to Recent or Favorites hides them' — remoteResults array is NOT cleared on tab switch; " +
                           "visibility is controlled by the View layer, not the VM")
        XCTAssertEqual(vm.tab, .recent,
                       "CLAUDE.md §7.2.1: tab changes to .recent on onTabChange(.recent)")
        XCTAssertTrue(vm.searched,
                      "CLAUDE.md §7.2.1: searched remains true across tab switches")
    }

    func test_runSearch_setsCommittedQuery_trimmed_evenBeforeClientReturns() {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in
            try await Task.sleep(for: .milliseconds(500))
            return []
        }
        let vm = SearchViewModel()
        vm.typed = "  mango  "
        vm.runSearch(client: mock)
        XCTAssertEqual(vm.committedQuery, "mango",
                       "CLAUDE.md §7.2.1: committedQuery = trimmed query set synchronously when runSearch fires; " +
                           "trimmed = 'mango' not '  mango  '")
    }

    func test_runSearch_clearsSearchError_onNewSearch() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in throw FoodSearchError.offline }
        let vm = SearchViewModel()
        vm.typed = "tea"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { vm.searchError != nil }
        XCTAssertNotNil(vm.searchError, "Pre-condition: searchError is set after first failing search")

        mock.searchHandler = { _, _ in [] }
        vm.typed = "tea2"
        vm.runSearch(client: mock)
        XCTAssertNil(vm.searchError,
                     "CLAUDE.md §7.2.1: 'searchError = nil' at the start of runSearch — " +
                         "a new search clears the previous error synchronously")
    }

    func test_selectRemote_hit_returnsSelectedFood_withRemoteProvenance() async throws {
        let mock = MockFoodSearchClient()
        mock.productHandler = { slug, _, _ in
            MockFoodSearchClient.makeProduct(
                found: true,
                cached: true,
                source: "tk",
                barcode: nil,
                slug: slug,
                name: "Whole Milk",
                brand: "Галичина",
                kcal: 61,
                protein: 3.2,
                fat: 3.5,
                carbs: 4.8
            )
        }
        let vm = SearchViewModel()
        let hit = MockFoodSearchClient.makeHit(slug: "moloko-1-galichyna", name: "Milk", kcal100: 61)
        let selected = await vm.selectRemote(hit: hit, client: mock)

        let food = try XCTUnwrap(selected, "selectRemote must return a SelectedFood for a proxy hit")
        XCTAssertEqual(food.name, "Whole Milk",
                       "CLAUDE.md §7.2.1 + SearchViewModel.makeSelectedFood: product.name wins over hit.name when present")
        XCTAssertEqual(food.brand, "Галичина",
                       "CLAUDE.md §7.2.1: brand from the product response")
        XCTAssertEqual(food.per100g.kcal, 61, accuracy: 0.001,
                       "CLAUDE.md §7.2.1: kcal from per100g.kcal. Spec: proxy.protein/fat/carbs map to CachedMacros.p/f/c")
        XCTAssertEqual(food.per100g.p, 3.2, accuracy: 0.001,
                       "CLAUDE.md §7.2.1: per100g.protein → CachedMacros.p")
        XCTAssertEqual(food.per100g.f, 3.5, accuracy: 0.001,
                       "CLAUDE.md §7.2.1: per100g.fat → CachedMacros.f")
        XCTAssertEqual(food.per100g.c, 4.8, accuracy: 0.001,
                       "CLAUDE.md §7.2.1: per100g.carbs → CachedMacros.c")
        if case let .remote(slug, barcode) = food.provenance {
            XCTAssertEqual(slug, "moloko-1-galichyna",
                           "CLAUDE.md §7.2.1: selectRemote sets provenance .remote(slug:) from the product slug")
            XCTAssertNil(barcode,
                         "CLAUDE.md §7.2.1: barcode is nil for a search-path hit (no barcode in /v1/product response)")
        } else {
            XCTFail("selectRemote must produce .remote provenance, got \(String(describing: food.provenance))")
        }
    }

    func test_selectRemote_productFoundFalse_returnsNil_perHonestMiss() async {
        let mock = MockFoodSearchClient()
        mock.productHandler = { slug, _, _ in
            MockFoodSearchClient.makeNotFoundProduct(slug: slug)
        }
        let vm = SearchViewModel()
        let hit = MockFoodSearchClient.makeHit(slug: "missing-slug", name: "Missing")
        let selected = await vm.selectRemote(hit: hit, client: mock)
        XCTAssertNil(selected,
                     "CLAUDE.md §7.2.1 + food-data-source.md §Consequences: 'Honesty rule intact. " +
                         "A barcode/search miss is surfaced, never faked.' " +
                         "selectRemote must return nil when product.found == false.")
    }

    func test_selectRemote_productNilFromClient_returnsNil() async {
        let mock = MockFoodSearchClient()
        mock.productHandler = { _, _, _ in nil }
        let vm = SearchViewModel()
        let hit = MockFoodSearchClient.makeHit(slug: "nil-response-slug", name: "NilFood")
        let selected = await vm.selectRemote(hit: hit, client: mock)
        XCTAssertNil(selected,
                     "CLAUDE.md §7.2.1: selectRemote returns nil when client.product returns nil (HTTP 404 path)")
    }
}
