import OSLog
import SwiftUI

struct OnboardingFlowView: View {

    let uid: String

    @Environment(AuthCoordinator.self) private var auth

    @State private var draft = OnboardingDraftViewModel()

    @State private var router = OnboardingRouter()

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")

    var body: some View {
        ZStack {
            OnbBackground()
                .ignoresSafeArea()

            stepContainer
                .padding(.top, headerTopPadding)
                .padding(.bottom, 28)
                .ignoresSafeArea(.keyboard, edges: .bottom)

            OnbHeader(
                step: stepNum,
                showsCounter: router.currentStep.isCounted,
                onBack: handleBack
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .ignoresSafeArea(edges: .top)
        .onAppear { Self.logger.info("OnboardingFlow.appear uid=\(uid, privacy: .private)") }
        .onDisappear { Self.logger.info("OnboardingFlow.disappear") }
    }

    private var stepContainer: some View {
        stepContent(for: router.currentStep)
            .id(router.currentStep)
            .transition(currentTransition)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(AppMotion.standard(duration: AppMotion.Duration.onbFwd), value: router.currentStep)
            .sensoryFeedback(.selection, trigger: router.currentStep)
    }

    @ViewBuilder
    private func stepContent(for step: OnboardingStep) -> some View {
        switch step {
        case .username:
            UsernameStepView(draft: draft) { handleNext(from: .username) }
        case .about:
            AboutStepView(draft: draft) { handleNext(from: .about) }
        case .body:
            BodyStepView(draft: draft) { handleNext(from: .body) }
        case .activity:
            ActivityStepView(draft: draft) { handleNext(from: .activity) }
        case .goal:
            GoalStepView(draft: draft) { handleNext(from: .goal) }
        case .pace:
            PaceStepView(draft: draft) { handleNext(from: .pace) }
        case .reveal:
            RevealStepView(draft: draft, uid: uid) { Self.logger.info("Reveal onFinished") }
        }
    }

    private var currentTransition: AnyTransition {
        switch router.lastDirection {
        case .forward: .onbStepForward
        case .backward: .onbStepBackward
        }
    }

    private var stepNum: Int {
        router.currentStep.counterIndex ?? 0
    }

    private var headerTopPadding: CGFloat {
        router.currentStep.isCounted ? 118 : 54
    }

    private func handleNext(from step: OnboardingStep) {
        router.goNext(from: step, goal: draft.goal)
    }

    private func handleBack() {
        if router.currentStep == .username {
            Self.logger.info("Username back chevron → signOut")
            Task {
                do {
                    try await auth.signOut()
                } catch {
                    Self.logger.error("Username back signOut failed: \(error.localizedDescription, privacy: .public)")
                }
            }
            return
        }
        _ = router.goBack(currentGoal: draft.goal)
    }
}

extension AnyTransition {

    static let onbStepForward: AnyTransition = .asymmetric(
        insertion: .offset(x: 24),
        removal: .identity
    )

    static let onbStepBackward: AnyTransition = .asymmetric(
        insertion: .offset(x: -24),
        removal: .identity
    )
}
