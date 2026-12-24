import os
import XCTest
@testable import Caloriest

nonisolated enum SessionEventsEar {

    private static let heard = OSAllocatedUnfairLock<[SessionEnd]>(initialState: [])

    private static let listening = Task.detached {
        for await end in SessionEvents.all {
            heard.withLock { $0.append(end) }
        }
    }

    static func skipWhenTheHostAppIsSignedIn() throws {
        try XCTSkipIf(
            AccountSession().signedInUid != nil,
            "The app that hosts the tests is signed in on this simulator and listens to the same session events: " +
                "an event of a test would sign it out or erase its copy. Run on a simulator where the app is signed out."
        )
    }

    static func open() async -> Int {
        _ = listening
        try? await Task.sleep(for: .milliseconds(150))
        return heard.withLock { $0.count }
    }

    static func events(since mark: Int, waitingForOne: Bool) async -> [SessionEnd] {
        let deadline = Date().addingTimeInterval(waitingForOne ? 3 : 0.3)
        while Date() < deadline {
            if waitingForOne, heard.withLock({ $0.count }) > mark { break }
            try? await Task.sleep(for: .milliseconds(20))
        }
        try? await Task.sleep(for: .milliseconds(100))
        return heard.withLock { Array($0.dropFirst(mark)) }
    }
}
