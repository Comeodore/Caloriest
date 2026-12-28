import Foundation
import OSLog

@Observable
final nonisolated class MeasurementsViewModel {

    private static let logger: Logger = .caloriest(.measurements)
    private static let noValue = "\u{2014}"

    private(set) var day: CalendarDay
    private(set) var saving: Bool = false
    private(set) var saveFailed: Bool = false

    private var typed: [MeasurementKind: String] = [:]
    private let dayClock: DayClock
    private let records: [BodyMeasurements]
    private let deletions: MeasurementsDeletionCoordinator
    private let repository: MeasurementsRepositoryProtocol

    init(
        day: CalendarDay,
        dayClock: DayClock,
        records: [BodyMeasurements],
        deletions: MeasurementsDeletionCoordinator,
        repository: MeasurementsRepositoryProtocol = RepositoryFactory.measurementsRepository()
    ) {
        self.day = day
        self.dayClock = dayClock
        self.records = records
        self.deletions = deletions
        self.repository = repository
    }

    var today: CalendarDay {
        dayClock.today
    }

    var recordedDays: Set<CalendarDay> {
        Set(records.map(\.day))
    }

    var hasChanges: Bool {
        measured != storedRecord
    }

    var problem: String? {
        if MeasurementKind.allCases.contains(where: isOutOfRange) { return NumericLimit.girth.message }
        return hasChanges || !storedRecord.isEmpty ? nil : String(localized: "Enter at least 1 measurement")
    }

    var fieldToFix: MeasurementKind {
        MeasurementKind.allCases.first(where: isOutOfRange) ?? .neck
    }

    func text(of kind: MeasurementKind) -> String {
        typed[kind] ?? storedText(of: kind)
    }

    func setText(_ text: String, of kind: MeasurementKind) {
        guard text != self.text(of: kind) else { return }
        typed[kind] = text
        saveFailed = false
    }

    func placeholder(of kind: MeasurementKind) -> String {
        guard storedRecord.isEmpty, let previous = records.last(where: { $0.day < day && $0[kind] != nil })?[kind] else {
            return Self.noValue
        }
        return DecimalText.shown(MacroFormat.oneDecimal(previous))
    }

    func isOutOfRange(_ kind: MeasurementKind) -> Bool {
        guard let value = value(of: kind), value != storedRecord[kind] else { return false }
        return !NumericLimit.girth.range.contains(value)
    }

    func leave(_ kind: MeasurementKind) {
        if value(of: kind) == nil { setText("", of: kind) }
    }

    func next(after kind: MeasurementKind) -> MeasurementKind? {
        let kinds = MeasurementKind.allCases
        return kinds.firstIndex(of: kind).flatMap { kinds.dropFirst($0 + 1).first }
    }

    func show(_ newDay: CalendarDay) {
        guard newDay <= today else { return }
        day = newDay
        typed = [:]
        saveFailed = false
    }

    @MainActor
    func save(uid: String) async -> Bool {
        guard !saving, problem == nil else { return false }
        guard hasChanges else { return true }
        saving = true
        saveFailed = false
        defer { saving = false }
        deletions.undo(recordId: storedRecord.id)
        do {
            try await repository.save(uid: uid, record: measured)
            return true
        } catch {
            Self.logger
                .error("[Measurements] save failed: \(error.localizedDescription, privacy: .public)")
            saveFailed = true
            return false
        }
    }

    private var storedRecord: BodyMeasurements {
        records.first { $0.day == day } ?? BodyMeasurements(day: day)
    }

    var measured: BodyMeasurements {
        var record = BodyMeasurements(day: day)
        for kind in MeasurementKind.allCases {
            record[kind] = value(of: kind)
        }
        return record
    }

    private func storedText(of kind: MeasurementKind) -> String {
        storedRecord[kind].map(MacroFormat.oneDecimal) ?? ""
    }

    private func value(of kind: MeasurementKind) -> Double? {
        guard let text = typed[kind], text != storedText(of: kind) else { return storedRecord[kind] }
        return Double(text)
    }
}
