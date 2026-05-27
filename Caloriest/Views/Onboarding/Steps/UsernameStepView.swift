import CaloriestShared
import OSLog
import SwiftUI

struct UsernameStepView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")

    let draft: OnboardingDraftViewModel
    let onNext: () -> Void

    @State private var vm = UsernameViewModel()
    @FocusState private var isInputFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            OnbContent {
                OnbHead(
                    title: "Pick a username",
                    sub: "This is how friends find you when they",
                    subBold: "share meals"
                )
                .padding(.bottom, 16)

                OnbBento {
                    HStack(spacing: 14) {
                        TextField(
                            "",
                            text: Binding(
                                get: { vm.typed },
                                set: { vm.typed = $0 }
                            ),
                            prompt: Text("username")
                                .foregroundStyle(AppColor.Onb.textTer)
                        )
                        .font(AppFont.usernameInput)
                        .tracking(-0.2)
                        .foregroundStyle(AppColor.Onb.text)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .keyboardType(.asciiCapable)
                        .submitLabel(.continue)
                        .focused($isInputFocused)
                        .onSubmit(handleSubmit)
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier(AccessibilityID.Onboarding.Username.textField)

                        OnbUsernamePill(state: vm.state)
                            .frame(width: 130, alignment: .trailing)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 18)
                }

                helperText
                    .padding(.horizontal, 6)
                    .padding(.top, 12)

                Spacer(minLength: 0)

                OnbWhy("Your username is the only thing other users see — your real name stays private")
            }

            OnbCta("Continue", disabled: vm.state != .available, onTap: handleContinue)
                .accessibilityIdentifier(AccessibilityID.Onboarding.Username.continueButton)
        }
        .onAppear(perform: handleAppear)
        .onDisappear {
            Self.logger
                .info(
                    "[Onb] Onb.username.disappear typedLength=\(vm.typed.count, privacy: .public) state=\(String(describing: vm.state), privacy: .public)"
                )
        }
    }

    private var helperText: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("3–20 chars · lowercase letters, digits, underscore")
                .font(AppFont.caption1)
                .tracking(-0.08)
                .lineSpacing(12 * 0.55)
                .foregroundStyle(AppColor.Onb.textSec)
            Text("Can be changed later")
                .font(.system(size: 12, weight: .semibold, design: .default))
                .tracking(-0.08)
                .foregroundStyle(AppColor.Onb.text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func handleAppear() {
        Self.logger
            .info(
                "[Onb] Onb.username.appear hasDraftUsername=\(!draft.username.isEmpty, privacy: .public) bounceBack=\(draft.usernameClaimError, privacy: .public)"
            )
        if !draft.username.isEmpty {
            vm.seed(draft.username)
        }
        if draft.usernameClaimError {
            vm.forceTaken()
            draft.usernameClaimError = false
        }
    }

    private func handleContinue() {
        guard vm.state == .available else {
            Self.logger.notice("[Onb] Onb.username.continue blocked state=\(String(describing: vm.state), privacy: .public)")
            return
        }
        Self.logger.info("[Onb] Onb.username.continue tap typed=\(vm.typed, privacy: .private)")
        draft.username = vm.typed
        isInputFocused = false
        onNext()
    }

    private func handleSubmit() {
        Self.logger.info("[Onb] Onb.username.submit state=\(String(describing: vm.state), privacy: .public)")
        if vm.state == .available {
            handleContinue()
        }
    }
}
