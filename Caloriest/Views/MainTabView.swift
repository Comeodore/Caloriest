import OSLog
import SwiftUI

struct MainTabView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "App.Lifecycle")

    let uid: String

    @Environment(AuthCoordinator.self) private var auth

    @State private var isSigningOut: Bool = false
    #if DEBUG
    @State private var isResetting: Bool = false
    #endif

    private let profileRepo = ProfileRepository()

    var body: some View {
        ZStack {
            AppColor.bgBase
                .ignoresSafeArea()

            VStack(spacing: 12) {
                Spacer()

                #if DEBUG
                Button(action: handleResetTap) {
                    Text(isResetting ? "Resetting…" : "Reset onboarding")
                        .font(AppFont.headline)
                        .foregroundStyle(AppColor.Onb.text)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(AppColor.Onb.tint, in: Capsule())
                        .overlay(
                            Capsule().strokeBorder(AppColor.Onb.border, lineWidth: 0.5)
                        )
                        .opacity(buttonsDisabled ? 0.45 : 1.0)
                }
                .buttonStyle(.plain)
                .disabled(buttonsDisabled)
                #endif

                Button(action: handleSignOutTap) {
                    Text("Sign out")
                        .font(AppFont.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(AppColor.accentWarn, in: Capsule())
                        .opacity(buttonsDisabled ? 0.45 : 1.0)
                }
                .buttonStyle(.plain)
                .disabled(buttonsDisabled)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .onAppear { Self.logger.info("[App] MainTab.appear uid=\(uid, privacy: .private)") }
        .onDisappear { Self.logger.info("[App] MainTab.disappear") }
    }

    private var buttonsDisabled: Bool {
        #if DEBUG
        return isSigningOut || isResetting
        #else
        return isSigningOut
        #endif
    }

    private func handleSignOutTap() {
        guard !buttonsDisabled else { return }
        isSigningOut = true
        Self.logger.info("[App] MainTab.signOut tap uid=\(uid, privacy: .private)")
        Task {
            do {
                try await auth.signOut()
                Self.logger.notice("[App] MainTab.signOut success")
            } catch {
                Self.logger.error("[App] MainTab.signOut failed: \(error.localizedDescription, privacy: .public)")
                isSigningOut = false
            }
        }
    }

    #if DEBUG
    private func handleResetTap() {
        guard !buttonsDisabled else { return }
        isResetting = true
        Self.logger.info("[App] MainTab.reset tap uid=\(uid, privacy: .private)")
        Task {
            do {
                try await profileRepo.resetUserData(uid: uid)
                Self.logger.notice("[App] MainTab.reset purge success — signing out")
                try await auth.signOut()
                Self.logger.notice("[App] MainTab.reset full flow success")
            } catch {
                Self.logger.error("[App] MainTab.reset failed: \(error.localizedDescription, privacy: .public)")
                isResetting = false
            }
        }
    }
    #endif
}
