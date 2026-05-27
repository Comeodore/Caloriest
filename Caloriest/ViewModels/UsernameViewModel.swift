import CaloriestShared
import Foundation
import OSLog

@Observable
final nonisolated class UsernameViewModel {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")

    var typed: String = "" {
        didSet { handleInputChange(previous: oldValue) }
    }

    private(set) var state: UsernamePillState = .empty
    private let repo: UsernameRepositoryProtocol
    private var debounceTask: Task<Void, Never>?

    init(repo: UsernameRepositoryProtocol = UsernameRepository()) {
        self.repo = repo
    }

    func forceTaken() {
        debounceTask?.cancel()
        debounceTask = nil
        state = .taken
        Self.logger.notice("[Onb] Onb.username.state forced=taken (bounce-back from Reveal)")
    }

    func seed(_ value: String) {
        let normalized = UsernameValidator.normalize(value)
        guard normalized != typed else { return }
        typed = normalized
    }

    private func handleInputChange(previous: String) {
        let normalized = UsernameValidator.normalize(typed)
        if normalized != typed {
            typed = normalized
            return
        }
        if normalized == previous { return }
        recompute(for: normalized)
    }

    private func recompute(for value: String) {
        debounceTask?.cancel()
        debounceTask = nil

        if value.isEmpty {
            transition(to: .empty)
            return
        }

        if !startsWithLowercaseLetter(value) {
            transition(to: .invalid)
            return
        }

        if value.count < 3 {
            transition(to: .short)
            return
        }

        if !UsernameValidator.isWellFormed(value) {
            transition(to: .invalid)
            return
        }

        if ReservedUsernames.contains(value) {
            Self.logger.info("[Onb] Onb.username.reserved candidate=\(value, privacy: .private)")
            transition(to: .taken)
            return
        }

        scheduleAvailabilityCheck(for: value)
    }

    private func scheduleAvailabilityCheck(for value: String) {
        if UITestEnvironment.isRunningUITests && UITestEnvironment.mockUsernameAvailable {
            transition(to: .available)
            return
        }
        let task = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(380))
            } catch {
                return
            }
            if Task.isCancelled { return }
            guard let self else { return }
            await self.runAvailabilityCheck(for: value)
        }
        debounceTask = task
    }

    private func runAvailabilityCheck(for value: String) async {
        Self.logger.info("[Onb] Onb.username.checkAvailability start typed=\(value, privacy: .private)")
        do {
            let taken = try await repo.isTaken(value)
            if Task.isCancelled { return }
            if typed != value { return }
            let next: UsernamePillState = taken ? .taken : .available
            Self.logger.notice("[Onb] Onb.username.state \(String(describing: next), privacy: .public)")
            transition(to: next)
        } catch is CancellationError {
            return
        } catch {
            if Task.isCancelled { return }
            if typed != value { return }
            Self.logger.error("[Onb] Onb.username.checkAvailability failed: \(error.localizedDescription, privacy: .public)")
            transition(to: .invalid)
        }
    }

    private func transition(to next: UsernamePillState) {
        guard state != next else { return }
        state = next
    }

    private func startsWithLowercaseLetter(_ value: String) -> Bool {
        guard let first = value.unicodeScalars.first else { return false }
        return first >= "a" && first <= "z"
    }
}
