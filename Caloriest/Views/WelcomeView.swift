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
                    .padding(.bottom, 28)

                continueWithGoogleButton
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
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
        .onAppear {
            brandDotTriggered.toggle()
            launch.markReady(.welcome)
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
                .padding(.bottom, 18)

            VStack(alignment: .leading, spacing: 10) {
                benefit("Scan a barcode or search the shops", systemImage: "barcode.viewfinder")
                benefit("See what is left for the day", systemImage: "circle.dotted.circle")
                benefit("Follow your weight at your own pace", systemImage: "chart.line.uptrend.xyaxis")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func benefit(_ text: LocalizedStringKey, systemImage: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(AppFont.callout)
                .foregroundStyle(AppColor.Onb.accent)
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(text)
                .font(AppFont.callout)
                .foregroundStyle(AppColor.Onb.textSec)
                .fixedSize(horizontal: false, vertical: true)
        }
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
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(AppColor.Onb.text)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
        }
        .buttonStyle(ContinueWithGooglePillStyle())
        .disabled(phase == .signingIn)
    }

    private func handleContinueTap() {
        guard phase != .signingIn else { return }
        phase = .signingIn
        Task {
            do {
                try await auth.signInWithGoogle()
                phase = .idle
            } catch AuthError.cancelled {
                phase = .idle
            } catch {
                Self.logger.error("[Onb] Welcome.continueWithGoogle failed: \(error.localizedDescription, privacy: .public)")
                phase = .failed(message: friendlyMessage(for: error))
            }
        }
    }

    private func friendlyMessage(for error: Error) -> String {
        if case AuthError.missingPresentingScene = error {
            return String(localized: "Couldn't find a window to present the sign-in sheet.")
        }
        if case AuthError.missingIdToken = error {
            return String(localized: "Google didn't return a sign-in token. Please try again.")
        }
        return String(localized: "Check your internet connection and try again.")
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
