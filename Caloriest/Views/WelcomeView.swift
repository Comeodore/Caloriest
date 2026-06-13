import CaloriestShared
import OSLog
import SwiftUI

struct WelcomeView: View {

    private static let logger: Logger = .caloriest(.onboarding)

    @Environment(AuthCoordinator.self) private var auth
    @Environment(LaunchCoordinator.self) private var launch

    @State private var phase: WelcomePhase = .idle
    @State private var brandDotTriggered: Bool = false

    var body: some View {
        ZStack {
            OnbBackground()
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer(minLength: 0)

                heroBlock
                    .padding(.bottom, 32)

                continueWithGoogleButton
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 14)

            if phase == .signingIn {
                LaunchSplash(
                    ready: false,
                    motionDisabled: true,
                    logContext: "welcome"
                ) {}
                    .transition(.opacity)
            }
        }
        .animation(AppMotion.ease, value: phase)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Welcome.view)
        .onAppear {
            Self.logger.info("[Onb] Welcome.appear")
            brandDotTriggered.toggle()
            launch.markReady(.welcome)
        }
        .onDisappear {
            Self.logger.info("[Onb] Welcome.disappear")
        }
        .alert(
            "Couldn't sign in",
            isPresented: Binding(
                get: { if case .failed = phase { true } else { false } },
                set: { if !$0 { phase = .idle } }
            ),
            presenting: phase.errorMessage
        ) { _ in
            Button("OK", role: .cancel) { phase = .idle }
        } message: { message in
            Text(message)
        }
    }

    private var heroBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(AppColor.brandOlive.opacity(0.18))
                        .frame(width: 13, height: 13)
                    Circle()
                        .fill(AppColor.brandOlive)
                        .frame(width: 7, height: 7)
                }
                .frame(width: 13, height: 13)
                .keyframeAnimator(initialValue: 0.7, trigger: brandDotTriggered) { view, scale in
                    view.scaleEffect(scale)
                } keyframes: { _ in
                    LinearKeyframe(
                        1.06,
                        duration: AppMotion.Duration.onbPop * 0.6,
                        timingCurve: AppMotion.standardCurve
                    )
                    LinearKeyframe(
                        1.0,
                        duration: AppMotion.Duration.onbPop * 0.4,
                        timingCurve: AppMotion.standardCurve
                    )
                }

                Text("Caloriest")
                    .font(AppFont.caption2.monospaced())
                    .tracking(1.76)
                    .textCase(.uppercase)
                    .foregroundStyle(AppColor.Onb.textSec)
            }
            .padding(.bottom, 22)

            Text("Track what you eat. Honestly")
                .font(AppFont.welcomeH1)
                .tracking(-0.8)
                .lineSpacing(38 * 0.08)
                .foregroundStyle(AppColor.Onb.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 14)

            Text("A calm space for your daily numbers")
                .font(AppFont.body)
                .tracking(-0.24)
                .lineSpacing(17 * 0.4)
                .foregroundStyle(AppColor.Onb.textSec)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var continueWithGoogleButton: some View {
        Button(action: handleContinueTap) {
            HStack(spacing: 12) {
                Text("G")
                    .font(AppFont.ctaBadge)
                    .foregroundStyle(AppColor.Onb.text)
                    .frame(width: 22, height: 22)
                    .background(AppColor.Onb.tintStrong, in: Circle())

                Text("Continue with Google")
                    .font(AppFont.headline)
                    .tracking(-0.43)
                    .foregroundStyle(AppColor.Onb.text)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 56)
        }
        .buttonStyle(ContinueWithGooglePillStyle())
        .disabled(phase == .signingIn)
        .accessibilityIdentifier(AccessibilityID.Welcome.continueButton)
    }

    private func handleContinueTap() {
        Self.logger.info("[Onb] Welcome.continueWithGoogle tap")
        guard phase != .signingIn else { return }
        phase = .signingIn
        Task {
            do {
                try await auth.signInWithGoogle()
                phase = .idle
            } catch AuthError.cancelled {
                Self.logger.info("[Onb] Welcome.continueWithGoogle cancelled")
                phase = .idle
            } catch {
                Self.logger.error("[Onb] Welcome.continueWithGoogle failed: \(error.localizedDescription, privacy: .public)")
                phase = .failed(message: friendlyMessage(for: error))
            }
        }
    }

    private func friendlyMessage(for error: Error) -> String {
        if case AuthError.missingPresentingScene = error {
            return "Couldn't find a window to present the sign-in sheet."
        }
        if case AuthError.missingIdToken = error {
            return "Google didn't return a sign-in token. Please try again."
        }
        if case let AuthError.underlying(underlying) = error {
            return underlying.localizedDescription
        }
        return error.localizedDescription
    }
}

private enum WelcomePhase: Equatable {
    case idle
    case signingIn
    case failed(message: String)

    var errorMessage: String? {
        if case let .failed(message) = self { return message }
        return nil
    }
}

private struct ContinueWithGooglePillStyle: ButtonStyle {

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(continueWithGoogleSurface)
            .clipShape(Capsule())
            .directionalBevel(
                highlight: AppColor.Onb.border,
                shadow: AppColor.Onb.borderDark
            )
    }

    private var continueWithGoogleSurface: some View {
        ZStack {
            Capsule()
                .fill(.ultraThinMaterial)
            Capsule()
                .fill(AppColor.Onb.elevated)
        }
    }
}
