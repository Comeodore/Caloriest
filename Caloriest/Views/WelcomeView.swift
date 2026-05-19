import OSLog
import SwiftUI

struct WelcomeView: View {

    @Environment(AuthCoordinator.self) private var auth

    @State private var signingIn: Bool = false
    @State private var signInError: SignInDisplayError?
    @State private var brandDotScale: CGFloat = 0.7

    private static let lifecycleLogger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")

    private static let authLogger = Logger(subsystem: "com.caloriest.app", category: "Auth")

    var body: some View {
        ZStack {
            AppColor.Onb.bg
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer(minLength: 0)

                heroBlock
                    .padding(.bottom, 32)

                continueWithGoogleButton
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 14)
        }
        .onAppear {
            Self.lifecycleLogger.info("Welcome.appear")
            withAnimation(AppMotion.standard(duration: 0.252)) {
                brandDotScale = 1.06
            }
            Task {
                try? await Task.sleep(for: .seconds(0.252))
                withAnimation(AppMotion.standard(duration: 0.168)) {
                    brandDotScale = 1.0
                }
            }
        }
        .onDisappear {
            Self.lifecycleLogger.info("Welcome.disappear")
        }
        .alert(item: $signInError) { displayError in
            Alert(
                title: Text("Couldn't sign in"),
                message: Text(displayError.message),
                dismissButton: .default(Text("OK"))
            )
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
                .scaleEffect(brandDotScale)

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
        .disabled(signingIn)
    }

    private func handleContinueTap() {
        Self.authLogger.info("Welcome.continueWithGoogle tap")
        guard !signingIn else { return }
        signingIn = true
        Task {
            do {
                try await auth.signInWithGoogle()
            } catch AuthError.cancelled {
                Self.authLogger.info("Welcome.continueWithGoogle cancelled")
            } catch {
                Self.authLogger.error("Welcome.continueWithGoogle failed: \(error.localizedDescription, privacy: .public)")
                signInError = SignInDisplayError(message: friendlyMessage(for: error))
            }
            signingIn = false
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

private struct SignInDisplayError: Identifiable, Equatable {
    let id = UUID()
    let message: String
}

private struct ContinueWithGooglePillStyle: ButtonStyle {

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(continueWithGoogleSurface)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(AppColor.Onb.border, lineWidth: 1)
                    .mask(
                        LinearGradient(
                            stops: [
                                .init(color: .black, location: 0.0),
                                .init(color: .black, location: 0.5),
                                .init(color: .clear, location: 0.5)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                Capsule()
                    .strokeBorder(AppColor.Onb.borderDark, lineWidth: 1)
                    .mask(
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0.5),
                                .init(color: .black, location: 0.5),
                                .init(color: .black, location: 1.0)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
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
