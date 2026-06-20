import CaloriestShared
import Foundation
import OSLog

nonisolated enum OnboardingStep: Hashable, CaseIterable {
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

    private static let logger: Logger = .caloriest(.onboarding)

    var path: [OnboardingStep] = [.about]

    var currentStep: OnboardingStep {
        path.last ?? .about
    }

    func goNext(from current: OnboardingStep, goal: Goal?) {
        let next = nextStep(from: current, goal: goal)
        Self.logger
            .info(
                "[Onb] router goNext from=\(String(describing: current), privacy: .public) to=\(String(describing: next), privacy: .public)"
            )
        path.append(next)
    }

    func goBack(currentGoal: Goal?) -> Bool {
        guard path.count > 1 else {
            Self.logger.info("[Onb] router goBack root (About) — caller must sign out")
            return false
        }
        if currentStep == .reveal && currentGoal == .maintain {
            Self.logger.info("[Onb] router goBack reveal→goal (maintain skipped TargetWeight)")
            while path.last != .goal && !path.isEmpty {
                path.removeLast()
            }
            return true
        }
        let removed = path.removeLast()
        Self.logger
            .info(
                "[Onb] router goBack pop=\(String(describing: removed), privacy: .public) now=\(String(describing: self.currentStep), privacy: .public)"
            )
        return true
    }

    func reset() {
        Self.logger.info("[Onb] router reset")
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
