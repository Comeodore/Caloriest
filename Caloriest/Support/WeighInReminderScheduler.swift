import Foundation
import OSLog
import UserNotifications

nonisolated struct WeighInReminderScheduler {

    private static let logger: Logger = .caloriest(.weight)

    let center: WeighInNotificationCenter

    init(center: WeighInNotificationCenter = SystemWeighInNotificationCenter()) {
        self.center = center
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.authorizationStatus()
    }

    func requestAuthorization() async -> Bool {
        await center.requestAuthorization()
    }

    func sync(_ reminder: WeighInReminder, loggedToday: Bool = false) async {
        guard reminder.enabled else {
            await cancelAll()
            return
        }
        let status = await center.authorizationStatus()
        guard Self.delivers(status) else {
            await cancelAll()
            return
        }
        if !loggedToday, let components = WeighInSchedule.repeatingComponents(for: reminder) {
            await syncRepeating(components: components)
        } else {
            await syncPrescheduled(reminder, after: WeighInSchedule.start(loggedToday: loggedToday))
        }
    }

    func cancelAll() async {
        let scheduled = await weighInIdentifiers()
        guard !scheduled.isEmpty else { return }
        center.remove(identifiers: scheduled)
        Self.logger.notice("[Weight] reminders cancelled count=\(scheduled.count, privacy: .public)")
    }

    private static func delivers(_ status: UNAuthorizationStatus) -> Bool {
        switch status {
        case .authorized: true
        case .notDetermined, .denied, .provisional, .ephemeral: false
        @unknown default: false
        }
    }

    private func weighInIdentifiers() async -> [String] {
        await center.pendingIdentifiers().filter { $0.hasPrefix(WeighInSchedule.identifierPrefix) }
    }

    private func syncRepeating(components: DateComponents) async {
        let stale = await weighInIdentifiers().filter { $0 != WeighInSchedule.repeatingIdentifier }
        if !stale.isEmpty {
            center.remove(identifiers: stale)
        }
        await center.schedule(
            identifier: WeighInSchedule.repeatingIdentifier,
            components: components,
            repeats: true
        )
        Self.logger.debug("[Weight] reminder scheduled as one repeating trigger")
    }

    private func syncPrescheduled(_ reminder: WeighInReminder, after start: Date) async {
        let occurrences = WeighInSchedule.nextOccurrences(
            of: reminder,
            after: start,
            limit: WeighInSchedule.prescheduleLimit
        )
        let wanted = occurrences.map(WeighInSchedule.identifier(for:))
        let wantedSet = Set(wanted)
        let scheduled = await weighInIdentifiers()
        let stale = scheduled.filter { !wantedSet.contains($0) }
        if !stale.isEmpty {
            center.remove(identifiers: stale)
        }
        let existing = Set(scheduled)
        var added = 0
        for (identifier, occurrence) in zip(wanted, occurrences) where !existing.contains(identifier) {
            await center.schedule(
                identifier: identifier,
                components: WeighInSchedule.triggerComponents(for: occurrence),
                repeats: false
            )
            added += 1
        }
        Self.logger
            .debug(
                "[Weight] reminders topped up pending=\(wanted.count, privacy: .public) added=\(added, privacy: .public) removed=\(stale.count, privacy: .public)"
            )
    }
}
