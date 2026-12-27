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

    private func picked(sizes: String) async throws -> SelectedFood {
        URLProtocolStub.respond(json: """
        {"items":[{"slug":"zakaz:milk","name":"Milk","kcal100":53,"protein100":3,"fat100":2.6,"carbs100":4.7,
         "isLiquid":true,"source":"zakaz",\(sizes)}]}
        """)
        let hits = try await makeClient().search(query: "milk").items
        return try XCTUnwrap(SearchViewModel.makeInstantSelectedFood(hit: XCTUnwrap(hits.first)))
    }

    func test_packageAndBarcode_ofASearchHit_areRead() async throws {
        let milk = try await picked(sizes: #""packageG":900,"defaultServingG":null,"barcode":"04820000000017""#)

        XCTAssertEqual(milk.packageG, 900)
        XCTAssertNil(milk.defaultServingG)
        XCTAssertEqual(milk.provenance, .remote(slug: "zakaz:milk", barcode: "04820000000017"))
    }
}
