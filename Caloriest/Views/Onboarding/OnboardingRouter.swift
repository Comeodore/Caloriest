import Foundation
import OSLog

nonisolated enum OnboardingStep: Hashable, CaseIterable {
    case username
    case about
    case body
    case activity
    case goal
    case targetWeight
    case reveal
}

nonisolated enum OnboardingStepDirection: Hashable {
    case forward
    case backward
}

extension OnboardingStep {

    var counterIndex: Int? {
        switch self {
        case .username: 1
        case .about: 2
        case .body: 3
        case .activity: 4
        case .goal: 5
        case .targetWeight: 6
        case .reveal: nil
        }
    }

    var isCounted: Bool {
        counterIndex != nil
    }

    static let countedStepCount: Int = OnboardingStep.allCases.filter(\.isCounted).count
}

@Observable
nonisolated final class OnboardingRouter {

    var path: [OnboardingStep] = [.username]

    var lastDirection: OnboardingStepDirection = .forward

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")

    var currentStep: OnboardingStep {
        path.last ?? .username
    }

    func goNext(from current: OnboardingStep, goal: Goal?) {
        let next = nextStep(from: current, goal: goal)
        Self.logger
            .info("router goNext from=\(String(describing: current), privacy: .public) to=\(String(describing: next), privacy: .public)")
        lastDirection = .forward
        path.append(next)
    }

    func goBack(currentGoal: Goal?) -> Bool {
        guard path.count > 1 else {
            Self.logger.info("router goBack root (Username) — caller must sign out")
            return false
        }
        if currentStep == .reveal && currentGoal == .maintain {
            Self.logger.info("router goBack reveal→goal (maintain skipped TargetWeight)")
            lastDirection = .backward
            while path.last != .goal && !path.isEmpty {
                path.removeLast()
            }
            return true
        }
        lastDirection = .backward
        let removed = path.removeLast()
        Self.logger
            .info(
                "router goBack pop=\(String(describing: removed), privacy: .public) now=\(String(describing: self.currentStep), privacy: .public)"
            )
        return true
    }

    func reset() {
        Self.logger.info("router reset")
        lastDirection = .backward
        path = [.username]
    }

    func popToUsername() {
        Self.logger.info("router popToUsername")
        lastDirection = .backward
        path = [.username]
    }

    private func nextStep(from current: OnboardingStep, goal: Goal?) -> OnboardingStep {
        switch current {
        case .username: .about
        case .about: .body
        case .body: .activity
        case .activity: .goal
        case .goal: goal == .maintain ? .reveal : .targetWeight
        case .targetWeight: .reveal
        case .reveal: .reveal
        }
    }
}
