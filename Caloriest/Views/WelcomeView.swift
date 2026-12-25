import AuthenticationServices
import OSLog
import SwiftUI

struct WelcomeView: View {

    private static let logger: Logger = .caloriest(.onboarding)

    @Environment(AuthCoordinator.self) private var auth
    @Environment(LaunchCoordinator.self) private var launch

    @State private var phase: WelcomePhase = .idle
    @State private var brandDotTriggered: Bool = false
    @State private var shown: Bool = false

    var body: some View {
        ZStack {
            OnbBackground()
                .ignoresSafeArea()

            WelcomeRings(shown: shown)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer(minLength: 0)

                heroBlock
                    .padding(.bottom, 28)

                if let notice = auth.notice {
                    Text(notice)
                        .font(AppFont.callout)
                        .foregroundStyle(AppColor.Onb.textSec)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, 16)
                }

                signInWithAppleButton
                    .staggeredRise(shown, order: 5)
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 14)
        }
        .animation(AppMotion.ease, value: phase)
        .onAppear {
            brandDotTriggered.toggle()
            launch.markReady(.welcome)
            start()
        }
        .onChange(of: launch.markIsTurning) { _, _ in start() }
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

    private func start() {
        guard !launch.markIsTurning else { return }
        shown = true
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
            .staggeredRise(shown, order: 0)

            Text("Track what you eat. Honestly")
                .font(AppFont.welcomeH1)
                .tracking(-0.8)
                .lineSpacing(38 * 0.08)
                .foregroundStyle(AppColor.Onb.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 18)
                .staggeredRise(shown, order: 1)

            VStack(alignment: .leading, spacing: 10) {
                benefit("Scan a barcode or search the shops", systemImage: "barcode.viewfinder")
                    .staggeredRise(shown, order: 2)
                benefit("See what is left for the day", systemImage: "circle.dotted.circle")
                    .staggeredRise(shown, order: 3)
                benefit("Follow your weight at your own pace", systemImage: "chart.line.uptrend.xyaxis")
                    .staggeredRise(shown, order: 4)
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

    private var signInWithAppleButton: some View {
        AppleSignInButton(action: handleContinueTap)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .overlay(alignment: .trailing) {
                if phase == .signingIn {
                    ProgressView()
                        .tint(AppColor.Onb.bg)
                        .padding(.trailing, 20)
                        .transition(.opacity)
                }
            }
            .disabled(phase == .signingIn)
    }

    private func handleContinueTap() {
        guard phase != .signingIn else { return }
        phase = .signingIn
        Task {
            do {
                try await auth.signIn()
                phase = .idle
            } catch AuthError.cancelled {
                phase = .idle
            } catch {
                Self.logger.error("[Onb] Welcome.signIn failed: \(String(describing: error), privacy: .public)")
                phase = .failed(message: friendlyMessage(for: error))
            }
        }
    }

    private func friendlyMessage(for error: Error) -> String {
        if case AuthError.anotherAccountOnThisPhone = error {
            return String(localized: "This phone still holds another account's diary. Sign in with that account first.")
        }
        return String(localized: "Check your connection and try again.")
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

private struct AppleSignInButton: View {
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        AppleSignInControl(isOnDark: colorScheme == .dark, action: action)
            .id(colorScheme)
    }
}

private struct AppleSignInControl: UIViewRepresentable {
    let isOnDark: Bool
    let action: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(action: action)
    }

    func makeUIView(context: Context) -> ASAuthorizationAppleIDButton {
        let button = ASAuthorizationAppleIDButton(type: .signIn, style: isOnDark ? .white : .black)
        button.cornerRadius = 28
        button.addTarget(context.coordinator, action: #selector(Coordinator.tapped), for: .touchUpInside)
        return button
    }

    func updateUIView(_ button: ASAuthorizationAppleIDButton, context: Context) {
        context.coordinator.action = action
    }

    final class Coordinator: NSObject {
        var action: () -> Void

        init(action: @escaping () -> Void) {
            self.action = action
        }

        @objc func tapped() {
            action()
        }
    }
}
