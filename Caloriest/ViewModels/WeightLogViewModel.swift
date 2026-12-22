import Foundation
import OSLog

@Observable
final nonisolated class WeightLogViewModel {

    private static let logger: Logger = .caloriest(.weight)

    let day: CalendarDay

    private let repository: WeightRepositoryProtocol

    var text: String
    var saving: Bool = false
    var saveFailed: Bool = false
    var kgToConfirm: Double?
    private(set) var rangeErrorCount: Int = 0
    private var typingFinished: Bool = false
    private let previousKg: Double?

    init(
        initialKg: Double?,
        day: CalendarDay = .today(),
        repository: WeightRepositoryProtocol = WeightRepository()
    ) {
        self.repository = repository
        self.day = day
        self.previousKg = initialKg
        self.text = initialKg.map(MacroFormat.oneDecimal) ?? ""
    }

    var parsedKg: Double? {
        Double(text)
    }

    var showsRangeError: Bool {
        guard let parsedKg else { return false }
        return NumericEntry.isWrong(parsedKg, in: WeightLimits.range, finished: typingFinished)
    }

    var canSave: Bool {
        parsedKg != nil && !saving
    }

    func setText(_ value: String) {
        guard text != value else { return }
        text = value
        saveFailed = false
        typingFinished = false
    }

    func finishTyping() {
        guard !typingFinished else { return }
        typingFinished = true
        if showsRangeError {
            rangeErrorCount += 1
        }
    }

    func save(uid: String) async -> Bool {
        guard !saving, let kg = parsedKg else { return false }
        finishTyping()
        switch WeightCheck.of(kg, previous: previousKg) {
        case .outOfRange:
            return false
        case .unusual:
            kgToConfirm = kg
            return false
        case .fine:
            return await write(kg, uid: uid)
        }
    }

    func saveConfirmed(uid: String) async -> Bool {
        guard !saving, let kg = parsedKg, WeightLimits.isInRange(kg) else { return false }
        kgToConfirm = nil
        return await write(kg, uid: uid)
    }

    private func write(_ kg: Double, uid: String) async -> Bool {
        saving = true
        saveFailed = false
        do {
            try await repository.upsert(uid: uid, day: day, kg: kg)
            saving = false
            return true
        } catch {
            Self.logger
                .error("[Weight] logWeight save failed: \(error.localizedDescription, privacy: .public)")
            saving = false
            saveFailed = true
            return false
        }
    }
}
