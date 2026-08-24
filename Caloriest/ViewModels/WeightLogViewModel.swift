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
    var clampCount: Int = 0

    init(
        initialKg: Double?,
        day: CalendarDay = .today(),
        repository: WeightRepositoryProtocol = WeightRepository()
    ) {
        self.repository = repository
        self.day = day
        self.text = initialKg.map(MacroFormat.oneDecimal) ?? ""
    }

    var parsedKg: Double? {
        Double(text)
    }

    var canSave: Bool {
        parsedKg != nil && !saving
    }

    func setText(_ value: String) {
        guard text != value else { return }
        text = value
        saveFailed = false
    }

    func commitClamp() {
        guard let kg = parsedKg else { return }
        let clamped = WeightLimits.clamp(kg)
        guard clamped != kg else { return }
        text = MacroFormat.oneDecimal(clamped)
        clampCount += 1
    }

    func save(uid: String) async -> Bool {
        guard !saving, let kg = parsedKg else { return false }
        commitClamp()
        let clamped = WeightLimits.clamp(kg)
        saving = true
        saveFailed = false
        do {
            try await repository.upsert(uid: uid, day: day, kg: clamped)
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
