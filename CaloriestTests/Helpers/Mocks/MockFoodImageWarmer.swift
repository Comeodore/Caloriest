import Foundation
@testable import Caloriest

final nonisolated class MockFoodImageWarmer: FoodImageWarming {

    var warmHandler: (([URL], TimeInterval) async -> Void)?
    private(set) var callCount = 0
    private(set) var allCalls: [(urls: [URL], deadline: TimeInterval)] = []

    var lastURLs: [URL]? {
        allCalls.last?.urls
    }

    var lastDeadline: TimeInterval? {
        allCalls.last?.deadline
    }

    func warm(urls: [URL], deadline: TimeInterval) async {
        callCount += 1
        allCalls.append((urls: urls, deadline: deadline))
        if let warmHandler {
            await warmHandler(urls, deadline)
        }
    }
}
