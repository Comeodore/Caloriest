import XCTest
@testable import Caloriest

@MainActor
final class ProxyContractHeaderTests: BaseTestCase {

    private let base = "https://stub.test"

    override func setUp() {
        super.setUp()
        URLProtocolStub.reset()
    }

    override func tearDown() {
        URLProtocolStub.reset()
        super.tearDown()
    }

    func test_everyRequestToTheServer_namesContract2() async throws {
        URLProtocolStub.respond(404, json: "{}")
        let session = URLProtocolStub.makeStubbedSession()
        let food = FoodSearchClient(baseURL: base, session: session, tokenProvider: { "token" })
        let images = RecipeImageClient(baseURL: base, session: session)
        let shares = RecipeShareClient(baseURL: base, session: session)
        let envelope = RecipeShareEnvelope(d: [])

        _ = try? await food.search(query: "milk")
        _ = try? await food.product(slug: "zakaz:1")
        _ = try? await food.barcode("04820000000017")
        _ = try? await food.aiLookup(query: "milk")
        _ = try? await images.upload(jpegData: Data([1]), bearer: "token")
        _ = try? await images.delete(id: "a", bearer: "token")
        _ = try? await images.deleteAllOwned(bearer: "token")
        _ = try? await shares.publish(envelope: envelope, bearer: "token")
        _ = try? await shares.fetch(token: "t")
        try? await shares.deleteOwned(bearer: "token")

        let requests = URLProtocolStub.captured()
        XCTAssertEqual(requests.count, 10)
        for request in requests {
            XCTAssertEqual(request.value(forHTTPHeaderField: "X-Caloriest-Contract"), "2", "\(String(describing: request.url))")
        }
    }

    func test_pictures_nameTheContractToTheServerOnly() throws {
        let own = try XCTUnwrap(URL(string: FoodImageCachePolicy.proxyImageURL(slug: "varus:buckwheat")))
        let shop = try XCTUnwrap(URL(string: "https://img.shop.test/a.jpg"))

        let ownRequest = FoodImagePipeline.request(for: own).urlRequest
        let shopRequest = FoodImagePipeline.request(for: shop).urlRequest

        XCTAssertEqual(ownRequest?.value(forHTTPHeaderField: "X-Caloriest-Contract"), "2")
        XCTAssertNil(shopRequest?.value(forHTTPHeaderField: "X-Caloriest-Contract"))
    }
}
