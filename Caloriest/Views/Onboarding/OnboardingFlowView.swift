import OSLog
import SwiftUI
import UIKit

struct OnboardingFlowView: View {

    private static let logger: Logger = .caloriest(.onboarding)
    private static let headerTop: CGFloat = 62

    let uid: String
    let onFinished: () -> Void

    @Environment(AuthCoordinator.self) private var auth

    @State private var draft: OnboardingDraftViewModel
    @State private var router: OnboardingRouter
    @State private var isSigningOut: Bool = false
    @State private var asksToSignOut: Bool = false
    @State private var signOutFailed: Bool = false
    @State private var hint: FormHint?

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

    var body: some View {
        @Bindable var router = router
        return ZStack {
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
                showsProgress: router.currentStep.isCounted,
                onBack: handleBack,
                backDisabled: isSigningOut
            )
            .padding(.top, Self.headerTop)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .hintToast($hint)
        .ignoresSafeArea(edges: .top)
        .onChange(of: router.path) { _, _ in hint = nil }
        .onChange(of: progress) { _, progress in store.save(progress) }
        .alert("Sign out?", isPresented: $asksToSignOut) {
            Button("Sign out", role: .destructive, action: signOut)
            Button("Stay", role: .cancel) {}
        } message: {
            Text("Your answers so far will be deleted.")
        }
        .failureAlert("Couldn't sign out", message: String(localized: "Please try again."), isPresented: $signOutFailed)
    }

    private func stepScreen(_ step: OnboardingStep) -> some View {
        stepContent(for: step)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.top, step.isCounted ? Self.headerTop + OnbHeader.barHeight + 8 : 54)
            .background(OnbBackground().ignoresSafeArea())
            .ignoresSafeArea(edges: .top)
            .toolbar(.hidden, for: .navigationBar)
            .navigationBarBackButtonHidden(true)
    }

    @ViewBuilder
    private func stepContent(for step: OnboardingStep) -> some View {
        switch step {
        case .about:
            AboutStepView(draft: draft) { handleNext(from: .about) }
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
        router.path.last(where: \.isCounted)?.counterIndex ?? 0
    }

    private func handleNext(from step: OnboardingStep) {
        Keyboard.dismiss()
        router.goNext(from: step, goal: draft.goal)
    }

    private func handleBack() {
        Wheels.settle()
        if router.currentStep == .about {
            asksToSignOut = !isSigningOut
            return
        }
        Keyboard.dismiss()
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
}
