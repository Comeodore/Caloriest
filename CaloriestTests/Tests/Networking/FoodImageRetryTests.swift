import Nuke
import XCTest
@testable import Caloriest

@MainActor
final class FoodImageRetryTests: BaseTestCase {

    private var pauses: [Duration] = []
    private var failures = 0

    override func setUp() {
        super.setUp()
        URLProtocolStub.reset()
    }

    override func tearDown() {
        URLProtocolStub.reset()
        super.tearDown()
    }

    private func load(thenAnswer: @escaping () -> Void) async throws -> UIImage {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [URLProtocolStub.self]
        let pipeline = ImagePipeline {
            $0.dataLoader = DataLoader(configuration: configuration)
            $0.imageCache = nil
        }
        let url = try XCTUnwrap(URL(string: "https://stub.test/v1/image/milk"))
        return try await FoodImagePipeline.image(
            for: ImageRequest(url: url),
            in: pipeline,
            pause: { [self] pause in
                pauses.append(pause)
                if pauses.count == 4 { thenAnswer() }
            },
            onFailure: { [self] in failures += 1 }
        )
    }

    private func answerWithPicture() {
        let picture = UIGraphicsImageRenderer(size: CGSize(width: 2, height: 2)).pngData { context in
            context.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
        }
        URLProtocolStub.setHandler { request in
            guard let url = request.url else { throw URLError(.badURL) }
            return (URLProtocolStub.makeResponse(statusCode: 200, url: url), picture)
        }
    }

    func test_pictureThatFailedOffline_isLoadedLater_withGrowingPauses() async throws {
        URLProtocolStub.setHandler { _ in throw URLError(.notConnectedToInternet) }

        _ = try await load(thenAnswer: answerWithPicture)

        XCTAssertEqual(pauses, [.seconds(5), .seconds(15), .seconds(60), .seconds(300)])
        XCTAssertEqual(failures, 4)
    }

    func test_serverFault_isTriedAgain() async throws {
        URLProtocolStub.respond(503, json: "{}")

        _ = try await load(thenAnswer: answerWithPicture)

        XCTAssertEqual(failures, 4)
    }

    func test_pictureThatDoesNotExist_isAskedForOnce() async {
        URLProtocolStub.respond(404, json: "{}")

        do {
            _ = try await load(thenAnswer: answerWithPicture)
            XCTFail("there is no picture")
        } catch {
            XCTAssertEqual(pauses, [])
            XCTAssertEqual(failures, 1)
            XCTAssertEqual(URLProtocolStub.captured().count, 1)
        }
    }
}
