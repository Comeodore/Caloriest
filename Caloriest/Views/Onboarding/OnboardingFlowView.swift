import OSLog
import SwiftUI
import UIKit

struct OnboardingFlowView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")
    private static let minYearWheelYear: Int = 1940

    let uid: String
    var onFinished: () -> Void = {}

    @Environment(AuthCoordinator.self) private var auth

    @State private var draft = OnboardingDraftViewModel()
    @State private var router = OnboardingRouter()
    @State private var yearWheelOpen: Bool = false
    @State private var yearWheelWorkingYear: Int = OnboardingFlowView.defaultBirthYear()
    @State private var isSigningOut: Bool = false

    private let profileRepo = ProfileRepository()

    private var yearWheelRange: ClosedRange<Int> {
        let currentYear = AppCalendar.shared.component(.year, from: Date())
        return Self.minYearWheelYear...(currentYear - 13)
    }

    var body: some View {
        ZStack {
            ZStack {
                OnbBackground()
                    .ignoresSafeArea()

                stepContainer
                    .padding(.top, headerTopPadding)

                OnbHeader(
                    step: stepNum,
                    showsCounter: router.currentStep.isCounted,
                    onBack: handleBack,
                    backDisabled: isSigningOut
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .ignoresSafeArea(edges: .top)

            if yearWheelOpen {
                OnbYearWheel(
                    value: $yearWheelWorkingYear,
                    range: yearWheelRange,
                    onClose: handleYearWheelClose,
                    onDone: handleYearWheelDone
                )
            }
        }
        .ignoresSafeArea(edges: .top)
        .animation(nil, value: yearWheelOpen)
        .onAppear { Self.logger.info("[Onb] OnboardingFlow.appear uid=\(uid, privacy: .private)") }
        .onDisappear { Self.logger.info("[Onb] OnboardingFlow.disappear") }
    }

    private var stepContainer: some View {
        stepContent(for: router.currentStep)
            .id(router.currentStep)
            .transition(currentTransition)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(AppMotion.standard(duration: AppMotion.Duration.onbFwd), value: router.currentStep)
    }

    @ViewBuilder
    private func stepContent(for step: OnboardingStep) -> some View {
        switch step {
        case .username:
            UsernameStepView(draft: draft) { handleNext(from: .username) }
        case .about:
            AboutStepView(
                draft: draft,
                onNext: { handleNext(from: .about) },
                onYearTap: handleYearWheelOpen
            )
        case .body:
            BodyStepView(draft: draft) { handleNext(from: .body) }
        case .activity:
            ActivityStepView(draft: draft) { handleNext(from: .activity) }
        case .goal:
            GoalStepView(draft: draft) { handleNext(from: .goal) }
        case .targetWeight:
            TargetWeightStepView(draft: draft) { handleNext(from: .targetWeight) }
        case .reveal:
            RevealStepView(
                draft: draft,
                router: router,
                uid: uid,
                profileRepo: profileRepo
            ) {
                Self.logger.info("[Onb] Reveal onFinished")
                onFinished()
            }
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
        dismissKeyboard()
        router.goNext(from: step, goal: draft.goal)
    }

    private func handleBack() {
        if router.currentStep == .username {
            guard !isSigningOut else {
                Self.logger.info("[Onb] Username back chevron tap ignored, signOut in flight")
                return
            }
            isSigningOut = true
            Self.logger.info("[Onb] Username back chevron → signOut")
            Task {
                defer { isSigningOut = false }
                do {
                    try await auth.signOut()
                } catch {
                    Self.logger.error("[Onb] Username back signOut failed: \(error.localizedDescription, privacy: .public)")
                }
            }
            return
        }
        dismissKeyboard()
        _ = router.goBack(currentGoal: draft.goal)
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }

    private func handleYearWheelOpen() {
        let seed = currentDraftYear() ?? Self.defaultBirthYear()
        yearWheelWorkingYear = seed
        Self.logger.info("[Onb] Onb.about.yearTap opens initial=\(seed, privacy: .public)")
        yearWheelOpen = true
    }

    private func handleYearWheelClose() {
        Self.logger.info("[Onb] Onb.about.yearWheel.close kept=\(currentDraftYear() ?? -1, privacy: .public)")
        yearWheelOpen = false
    }

    private func handleYearWheelDone() {
        Self.logger.info("[Onb] Onb.about.yearWheel.done picked=\(yearWheelWorkingYear, privacy: .public)")
        let components = DateComponents(year: yearWheelWorkingYear, month: 1, day: 1)
        if let date = AppCalendar.shared.date(from: components) {
            draft.dateOfBirth = date
        }
        yearWheelOpen = false
    }

    private func currentDraftYear() -> Int? {
        guard let dob = draft.dateOfBirth else { return nil }
        return AppCalendar.shared.component(.year, from: dob)
    }

    private static func defaultBirthYear() -> Int {
        let currentYear = AppCalendar.shared.component(.year, from: Date())
        return currentYear - 30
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
