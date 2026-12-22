import Foundation

nonisolated struct OnboardingProgressStore {

    struct Progress: Codable, Equatable {
        var answers: OnboardingDraftViewModel.Answers
        var steps: [OnboardingStep]
    }

    private let defaults: UserDefaults
    private let key: String

    init(uid: String, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.key = "onboardingProgress.\(uid)"
    }

    func load() -> Progress? {
        guard let data = defaults.data(forKey: key),
              let progress = try? JSONDecoder().decode(Progress.self, from: data),
              progress.steps.first == .about else { return nil }
        return progress
    }

    func save(_ progress: Progress) {
        guard let data = try? JSONEncoder().encode(progress) else { return }
        defaults.set(data, forKey: key)
    }

    func clear() {
        defaults.removeObject(forKey: key)
    }
}
