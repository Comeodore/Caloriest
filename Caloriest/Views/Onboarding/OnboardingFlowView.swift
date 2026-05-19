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

            if showsHeader {
                VStack(spacing: 0) {
                    OnbHeader(
                        stepNum: stepNum,
                        progressIdx: stepNum,
                        onBack: handleBack
                    )
                    Spacer(minLength: 0)
                }
                .padding(.top, 54)
                .ignoresSafeArea(edges: .bottom)
            }

            if router.currentStep == .reveal {
                VStack(spacing: 0) {
                    HStack {
                        OnbBackChevron(onTap: handleBack)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    Spacer(minLength: 0)
                }
                .padding(.top, 54)
                .ignoresSafeArea(edges: .bottom)
            }
        }
        .ignoresSafeArea(edges: .top)
        .onAppear { Self.logger.info("OnboardingFlow.appear uid=\(uid, privacy: .private)") }
        .onDisappear { Self.logger.info("OnboardingFlow.disappear") }
    }

    private var stepContainer: some View {
        ZStack {
            stepContent(for: router.currentStep)
                .id(router.currentStep)
                .transition(currentTransition)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(AppMotion.standard(duration: AppMotion.Duration.onbFwd), value: router.currentStep)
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

    private var showsHeader: Bool {
        router.currentStep.isCounted
    }

    private var stepNum: Int {
        router.currentStep.counterIndex ?? 0
    }

    private var headerTopPadding: CGFloat {
        showsHeader ? 118 : 54
    }

    private func handleNext(from step: OnboardingStep) {
        router.goNext(from: step, goal: draft.goal)
    }

    private func handleBack() {
        Haptics.impact(.light)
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

private struct OnbStepOffset: ViewModifier {

    let x: CGFloat

    func body(content: Content) -> some View {
        content.offset(x: x)
    }
}

extension AnyTransition {

    static let onbStepForward: AnyTransition = makeOnbStepTransition(offset: 24)

    static let onbStepBackward: AnyTransition = makeOnbStepTransition(offset: -24)

    private static func makeOnbStepTransition(offset: CGFloat) -> AnyTransition {
        let slide = AnyTransition.modifier(
            active: OnbStepOffset(x: offset),
            identity: OnbStepOffset(x: 0)
        )
        return .asymmetric(
            insertion: slide.combined(with: .opacity),
            removal: .identity
        )
    }
}
