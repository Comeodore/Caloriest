import Foundation
import UserNotifications
@testable import Caloriest

final nonisolated class MockWeighInNotificationCenter: WeighInNotificationCenter {

    struct ScheduledCall: Equatable {
        let identifier: String
        let components: DateComponents
        let repeats: Bool
    }

    var status: UNAuthorizationStatus = .authorized
    var requestAuthorizationResult = true

    private(set) var pendingStore: [String] = []
    private(set) var scheduledCalls: [ScheduledCall] = []
    private(set) var removedCalls: [[String]] = []
    private(set) var requestAuthorizationCallCount = 0
    private(set) var authorizationStatusCallCount = 0

    func seedPending(_ identifiers: [String]) {
        pendingStore = identifiers
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        authorizationStatusCallCount += 1
        return status
    }

    func requestAuthorization() async -> Bool {
        requestAuthorizationCallCount += 1
        return requestAuthorizationResult
    }

    func pendingIdentifiers() async -> [String] {
        pendingStore
    }

    func schedule(identifier: String, components: DateComponents, repeats: Bool) async {
        scheduledCalls.append(ScheduledCall(identifier: identifier, components: components, repeats: repeats))
        if !pendingStore.contains(identifier) {
            pendingStore.append(identifier)
        }
    }

    func remove(identifiers: [String]) {
        removedCalls.append(identifiers)
        let removedSet = Set(identifiers)
        pendingStore.removeAll { removedSet.contains($0) }
    }
}
