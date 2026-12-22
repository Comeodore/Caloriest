import Foundation
import OSLog
import UserNotifications

nonisolated protocol WeighInNotificationCenter {

    func authorizationStatus() async -> UNAuthorizationStatus
    func requestAuthorization() async -> Bool
    func pendingIdentifiers() async -> [String]
    func schedule(identifier: String, components: DateComponents, repeats: Bool) async
    func remove(identifiers: [String])
}

nonisolated struct SystemWeighInNotificationCenter: WeighInNotificationCenter {

    private static let logger: Logger = .caloriest(.weight)
    private static let title = String(localized: "Time to weigh in")
    private static let body = String(localized: "Step on the scale — logging takes seconds.")

    private var center: UNUserNotificationCenter {
        UNUserNotificationCenter.current()
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    func requestAuthorization() async -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .sound])
        } catch {
            Self.logger
                .error("[Weight] requestAuthorization failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    func pendingIdentifiers() async -> [String] {
        await center.pendingNotificationRequests().map(\.identifier)
    }

    func schedule(identifier: String, components: DateComponents, repeats: Bool) async {
        let content = UNMutableNotificationContent()
        content.title = Self.title
        content.body = Self.body
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: identifier,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: repeats)
        )
        do {
            try await center.add(request)
        } catch {
            Self.logger
                .error(
                    "[Weight] schedule failed: id=\(identifier, privacy: .public) msg=\(error.localizedDescription, privacy: .public)"
                )
        }
    }

    func remove(identifiers: [String]) {
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }
}
