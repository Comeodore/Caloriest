import OSLog
import SwiftUI
import UIKit

struct OnboardingFlowView: View {

    private static let logger: Logger = .caloriest(.onboarding)
    private static let minYearWheelYear: Int = 1940

    let uid: String
    let onFinished: () -> Void

    @Environment(AuthCoordinator.self) private var auth

    @State private var draft: OnboardingDraftViewModel
    @State private var router: OnboardingRouter
    @State private var yearWheelOpen: Bool = false
    @State private var yearWheelWorkingYear: Int = OnboardingFlowView.defaultBirthYear()
    @State private var isSigningOut: Bool = false
    @State private var asksToSignOut: Bool = false
    @State private var signOutFailed: Bool = false

    private let profileRepo = ProfileRepository()
    private let store: OnboardingProgressStore

    init(uid: String, onFinished: @escaping () -> Void = {}) {
        self.uid = uid
        self.onFinished = onFinished
        let store = OnboardingProgressStore(uid: uid)
        self.store = store
        let draft = OnboardingDraftViewModel()
        let progress = store.load()
        if let progress {
            draft.answers = progress.answers
        }
        self._draft = State(initialValue: draft)
        self._router = State(initialValue: OnboardingRouter(path: progress?.steps ?? [.about]))
    }

    private var progress: OnboardingProgressStore.Progress {
        OnboardingProgressStore.Progress(answers: draft.answers, steps: router.path)
    }

    private var yearWheelRange: ClosedRange<Int> {
        let currentYear = CalendarDay.today().year
        return Self.minYearWheelYear...(currentYear - 13)
    }

    var body: some View {
        @Bindable var router = router
        return ZStack {
            ZStack {
                NavigationStack(path: $router.path) {
                    OnbBackground()
                        .ignoresSafeArea()
                        .toolbar(.hidden, for: .navigationBar)
                        .navigationDestination(for: OnboardingStep.self) { step in
                            stepScreen(step)
                        }
                }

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
        .onChange(of: progress) { _, progress in store.save(progress) }
        .alert("Sign out?", isPresented: $asksToSignOut) {
            Button("Sign out", role: .destructive, action: signOut)
            Button("Stay", role: .cancel) {}
        } message: {
            Text("Your answers so far will be deleted.")
        }
        .alert("Couldn't sign out", isPresented: $signOutFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Please try again.")
        }
    }

    private func stepScreen(_ step: OnboardingStep) -> some View {
        stepContent(for: step)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.top, step.isCounted ? 118 : 54)
            .background(OnbBackground().ignoresSafeArea())
            .ignoresSafeArea(edges: .top)
            .toolbar(.hidden, for: .navigationBar)
            .navigationBarBackButtonHidden(true)
    }

    @ViewBuilder
    private func stepContent(for step: OnboardingStep) -> some View {
        switch step {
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
                uid: uid,
                profileRepo: profileRepo
            ) {
                store.clear()
                onFinished()
            }
        }
    }

    private var stepNum: Int {
        router.currentStep.counterIndex ?? 0
    }

    private func handleNext(from step: OnboardingStep) {
        dismissKeyboard()
        router.goNext(from: step, goal: draft.goal)
    }

    private func handleBack() {
        if router.currentStep == .about {
            asksToSignOut = !isSigningOut
            return
        }
        dismissKeyboard()
        _ = router.goBack(currentGoal: draft.goal)
    }

    private func signOut() {
        isSigningOut = true
        Task {
            defer { isSigningOut = false }
            do {
                try await auth.signOut(losingUnsentChanges: true)
                store.clear()
            } catch {
                Self.logger.error("[Onb] About back signOut failed: \(error.localizedDescription, privacy: .public)")
                signOutFailed = true
            }
        }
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
        yearWheelOpen = true
    }

    private func handleYearWheelClose() {
        yearWheelOpen = false
    }

    private func handleYearWheelDone() {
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
        let currentYear = CalendarDay.today().year
        return currentYear - 30
    }
}
