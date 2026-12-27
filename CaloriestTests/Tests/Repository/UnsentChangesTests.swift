import CaloriestStore
import os
import XCTest
@testable import Caloriest

@MainActor
final class UnsentChangesTests: LocalStoreTestCase {

    func test_aSave_doesNotWaitForTheServer() async throws {
        let data = try await makeData(started: false, timeout: 60)
        let userId = UUID()
        let token = "cal_\(userId.uuidString.replacingOccurrences(of: "-", with: ""))_\(String(repeating: "k", count: 43))"
        try await data.sync.use(Session(userId: userId, token: token), appleSub: "001234.apple-user")
        let answer = DispatchSemaphore(value: 0)
        URLProtocolStub.setHandler { request in
            guard let url = request.url else { throw URLError(.badURL) }
            _ = answer.wait(timeout: .now() + 30)
            return (URLProtocolStub.makeResponse(statusCode: 503, url: url), Data("{}".utf8))
        }
        let serverHasAnswered = OSAllocatedUnfairLock(initialState: false)
        let sync = Task {
            _ = try? await data.sync.sendChanges()
            serverHasAnswered.withLock { $0 = true }
        }
        await pollUntil(timeout: 10) { URLProtocolStub.captured().count == 1 }

        try await FoodRepository(data: data).saveCustomFood(.makeMock(name: "Apple"), uid: uid)

        XCTAssertFalse(serverHasAnswered.withLock { $0 },
                       "A write is finished when the phone has it; no screen awaits the server.")
        XCTAssertEqual(URLProtocolStub.captured().count, 1, "The repository itself never calls the server for a save.")
        let library = await data.value(.libraryFoods)
        XCTAssertEqual(library.map(\.name), ["Apple"], "The product is on the phone while the server is still silent.")
        answer.signal()
        await sync.value
    }
}
