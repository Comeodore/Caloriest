import XCTest
@testable import Caloriest

@MainActor
final class PackSizeTests: BaseTestCase {

    override func setUp() {
        super.setUp()
        URLProtocolStub.reset()
    }

    override func tearDown() {
        URLProtocolStub.reset()
        super.tearDown()
    }

    private func makeClient() -> FoodSearchClient {
        FoodSearchClient(
            baseURL: "https://stub.test",
            session: URLProtocolStub.makeStubbedSession(),
            tokenProvider: { "token" }
        )
    }

    private func picked(sizes: String, source: String = "zakaz") async throws -> SelectedFood {
        URLProtocolStub.respond(json: """
        {"items":[{"slug":"\(source):milk","name":"Milk","kcal100":53,"protein100":3,"fat100":2.6,"carbs100":4.7,
         "isLiquid":true,"source":"\(source)",\(sizes)}]}
        """)
        let hits = try await makeClient().search(query: "milk").items
        return try XCTUnwrap(SearchViewModel.makeInstantSelectedFood(hit: XCTUnwrap(hits.first)))
    }

    func test_wholePack_isNotOfferedAsTheAmount_withTodaysServer() async throws {
        let milk = try await picked(sizes: #""defaultServingG":900"#)

        XCTAssertNil(milk.defaultServingG)
        XCTAssertEqual(milk.packageG, 900)
        XCTAssertEqual(CartItem.food(milk).defaultGrams, 100)
    }

    func test_wholePack_isNotOfferedAsTheAmount_afterAScan() async throws {
        URLProtocolStub.respond(json: """
        {"found":true,"source":"silpo","slug":"silpo:milk","name":"Milk","defaultServingG":900,
         "per100g":{"kcal":53,"protein":3,"fat":2.6,"carbs":4.7}}
        """)
        let product = try await makeClient().barcode("04820000000017")

        let milk = try XCTUnwrap(ScanViewModel.makeSelectedFood(barcode: "04820000000017", product: XCTUnwrap(product)))

        XCTAssertNil(milk.defaultServingG)
        XCTAssertEqual(milk.packageG, 900)
    }

    func test_realServing_isKept() async throws {
        let borsch = try await picked(sizes: #""defaultServingG":300"#, source: "gemini")

        XCTAssertEqual(borsch.defaultServingG, 300)
        XCTAssertNil(borsch.packageG)
    }

    func test_packageAndBarcode_ofTheNewContract_areRead() async throws {
        let milk = try await picked(sizes: #""packageG":900,"defaultServingG":null,"barcode":"04820000000017""#)

        XCTAssertEqual(milk.packageG, 900)
        XCTAssertNil(milk.defaultServingG)
        XCTAssertEqual(milk.provenance, .remote(slug: "zakaz:milk", barcode: "04820000000017"))
    }
}
