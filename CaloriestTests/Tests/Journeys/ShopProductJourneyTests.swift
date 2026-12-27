import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class ShopProductJourneyTests: JourneyTestCase {

    private let ean13 = "4820000000017"
    private let barcodePath = "/v1/barcode/04820000000017"
    private let foundMilk = """
    {"found":true,"source":"silpo","slug":"silpo:milk","name":"Milk","brand":"Fresh","barcode":"04820000000017",
     "per100g":{"kcal":53,"protein":3,"fat":2.6,"carbs":4.7}}
    """
    private let shelf = """
    {"items":[{"slug":"silpo:milk","name":"Milk","brand":"Fresh","barcode":"4820000000017","kcal100":53,"protein100":3,
     "fat100":2.6,"carbs100":4.7,"source":"silpo"}]}
    """

    private func client(of phone: Phone) -> FoodSearchClient {
        let token = phone.data.vault.token
        return FoodSearchClient(
            baseURL: Self.server,
            session: URLProtocolStub.makeStubbedSession(),
            tokenProvider: { token }
        )
    }

    private func requests(to path: String) -> Int {
        URLProtocolStub.captured().count { $0.url?.path() == path }
    }

    private func history(in data: LocalData) async -> ProductHistory {
        await ProductHistory(foods: data.value(.libraryFoods), entries: data.value(.recentDiary))
    }

    private func scanMilk(on phone: Phone) async throws -> CartItem {
        let scan = ScanViewModel(
            uid: uid,
            foodRepository: FoodRepository(data: phone.data),
            client: client(of: phone),
            imageWarmer: MockFoodImageWarmer(),
            camera: MockScannerCamera()
        )
        await scan.engine.start()
        scan.engine.handleBarcode(ean13)
        await scan.engine.lookupTask?.value
        var detected: SelectedFood?
        if case let .detected(food) = scan.engine.stage { detected = food }
        let food = try unwrapped(detected, "The scanner shows the product. It shows \(scan.engine.stage).")
        return await history(in: phone.data).remembering(.food(food))
    }

    private func pickMilkFromTheSearch(on phone: Phone) async throws -> CartItem {
        let client = client(of: phone)
        let search = SearchViewModel(seed: "milk", imageWarmer: MockFoodImageWarmer())
        search.engine.runSeededSearch(client: client)
        await search.engine.searchTask?.value
        let hit = try unwrapped(search.engine.results.first, "The shelf shows the milk.")
        let history = await history(in: phone.data)
        if let own = OwnProducts(foods: history.foods).match(barcode: hit.barcode, slug: hit.slug) {
            return try history.remembering(cartItem(own))
        }
        let instant = try CartItem.food(unwrapped(SearchViewModel.makeInstantSelectedFood(hit: hit)))
        let pick = await RemotePick.resolve(hit, client: client) {
            SearchViewModel.makeEnrichedSelectedFood(hit: hit, product: $0)
        }
        let enriched = try CartItem.food(unwrapped(pick.value))
        return try unwrapped(CartItem.replacing([instant], id: instant.id, with: enriched).first)
    }

    private func assertMilk(
        loggedAs kcal: [Double],
        in data: LocalData,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        let rows = await entries(on: today, in: data)
        let library = await data.value(.libraryFoods)
        XCTAssertEqual(rows.map(\.name), kcal.map { _ in "Milk" }, file: file, line: line)
        XCTAssertEqual(rows.map(\.cachedMacros.kcal), kcal, file: file, line: line)
        XCTAssertEqual(library.map(\.name), ["Milk"], "The library holds the product once.", file: file, line: line)
    }

    func test_scannedProduct_isLogged_andTheNextScanFindsItWithoutTheServer() async throws {
        server.shopAnswers(barcodePath, with: foundMilk)
        let phone = try await signedInPhone()
        let scanned = try await scanMilk(on: phone)
        await add([(scanned, "200")], to: .breakfast, on: today, in: phone.data)
        await assertMilk(loggedAs: [106], in: phone.data)
        XCTAssertEqual(requests(to: barcodePath), 1)

        let scannedAgain = try await scanMilk(on: phone)

        XCTAssertEqual(requests(to: barcodePath), 1, "The user's own product needs no server.")
        XCTAssertEqual(scannedAgain.defaultGrams, 200, "The amount of the last time is offered.")
        await add([(scannedAgain, "300")], to: .snacks, on: today, in: phone.data)
        await assertMilk(loggedAs: [106, 159], in: phone.data)
    }

    func test_productPickedFromTheSearch_isLogged_andStaysOneProductWhenPickedAgain() async throws {
        server.shopAnswers("/v1/search", with: shelf)
        server.shopAnswers("/v1/product", with: foundMilk)
        let phone = try await signedInPhone()

        let picked = try await pickMilkFromTheSearch(on: phone)
        await add([(picked, "200")], to: .breakfast, on: today, in: phone.data)

        await assertMilk(loggedAs: [106], in: phone.data)
        let pickedAgain = try await pickMilkFromTheSearch(on: phone)
        await add([(pickedAgain, "300")], to: .snacks, on: today, in: phone.data)
        await assertMilk(loggedAs: [106, 159], in: phone.data)
        await phone.sync.send()
        await waitUntilNothingWaits(on: phone.data)
        XCTAssertEqual(server.rows(.foods).map { $0["catalogSlug"] }, [.text("silpo:milk")])
        XCTAssertEqual(server.rows(.diaryEntries).count, 2)
    }
}
