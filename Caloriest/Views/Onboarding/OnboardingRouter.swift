import Foundation

nonisolated enum OnboardingStep: String, Codable, CaseIterable {
    case about
    case body
    case activity
    case goal
    case targetWeight
    case reveal
}

extension OnboardingStep {

    static let countedStepCount: Int = OnboardingStep.allCases.filter(\.isCounted).count

    var counterIndex: Int? {
        switch self {
        case .about: 1
        case .body: 2
        case .activity: 3
        case .goal: 4
        case .targetWeight: 5
        case .reveal: nil
        }
    }

    var isCounted: Bool {
        counterIndex != nil
    }
}

@Observable
final nonisolated class OnboardingRouter {

    var path: [OnboardingStep]

    init(path: [OnboardingStep] = [.about]) {
        self.path = path
    }

    var currentStep: OnboardingStep {
        path.last ?? .about
    }

    func goNext(from current: OnboardingStep, goal: Goal?) {
        let next = nextStep(from: current, goal: goal)
        path.append(next)
    }

    func goBack(currentGoal: Goal?) -> Bool {
        guard path.count > 1 else {
            return false
        }
        if currentStep == .reveal && currentGoal == .maintain {
            while path.last != .goal && !path.isEmpty {
                path.removeLast()
            }
            return true
        }
        path.removeLast()
        return true
    }

    func reset() {
        path = [.about]
    }

    private func nextStep(from current: OnboardingStep, goal: Goal?) -> OnboardingStep {
        switch current {
        case .about: .body
        case .body: .activity
        case .activity: .goal
        case .goal: goal == .maintain ? .reveal : .targetWeight
        case .targetWeight: .reveal
        case .reveal: .reveal
        }
    }
}
