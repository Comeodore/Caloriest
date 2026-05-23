import OSLog
import SwiftUI

struct ProfileView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Profile")

    let uid: String

    @Environment(AuthCoordinator.self) private var auth
    @AppStorage("appearance") private var appearance: String = "light"

    @State private var user: AppUser?
    @State private var phase: SignOutPhase = .idle
    @State private var showSignOutConfirm: Bool = false
    @State private var signOutTapCount: Int = 0
    #if DEBUG
    @State private var isResetting: Bool = false
    #endif

    private let profileRepo = ProfileRepository()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                largeTitle

                identityCard
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 16)

                appearanceGroup
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)

                signOutGroup
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)

                #if DEBUG
                debugGroup
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                #endif
            }
            .padding(.bottom, 46)
        }
        .scrollIndicators(.hidden)
        .onAppear {
            Self.logger.info("[Profile] appear uid=\(uid, privacy: .private)")
        }
        .onDisappear {
            Self.logger.info("[Profile] disappear")
        }
        .onChange(of: appearance) { _, newValue in
            Self.logger.info("[Profile] appearance changed: \(newValue, privacy: .public)")
        }
        .task(id: uid) {
            Self.logger.info("[Profile] task.attach observeUser uid=\(uid, privacy: .private)")
            for await next in profileRepo.observeUser(uid: uid) {
                user = next
            }
            Self.logger.info("[Profile] task.detach observeUser uid=\(uid, privacy: .private)")
        }
        .sensoryFeedback(.impact(weight: .heavy), trigger: signOutTapCount)
        .sensoryFeedback(.warning, trigger: signOutTapCount)
        .confirmationDialog(
            "Sign out of Caloriest?",
            isPresented: $showSignOutConfirm,
            titleVisibility: .visible
        ) {
            Button("Sign out", role: .destructive, action: confirmSignOut)
            Button("Cancel", role: .cancel) {
                Self.logger.info("[Profile] signOut cancelled by user")
            }
        }
        .alert(
            "Couldn't sign out",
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

    private var largeTitle: some View {
        HStack {
            Text("Profile")
                .font(AppFont.largeTitle)
                .kerning(0.37)
                .foregroundStyle(AppColor.textPrimary)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    private var identityCard: some View {
        glassCard(padding: 20, radius: 20) {
            HStack(spacing: 14) {
                avatarCircle
                VStack(alignment: .leading, spacing: 2) {
                    Text(displayName)
                        .font(.system(size: 20, weight: .bold, design: .default))
                        .kerning(-0.3)
                        .foregroundStyle(AppColor.textPrimary)
                        .lineLimit(1)
                    Text(usernameHandle)
                        .font(.system(size: 14, weight: .regular, design: .default))
                        .kerning(-0.08)
                        .foregroundStyle(AppColor.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private var avatarCircle: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [
                            AppColor.avatarGradientStart,
                            AppColor.avatarGradientEnd
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Text(initials)
                .font(.system(size: 22, weight: .bold, design: .default))
                .kerning(-0.4)
                .foregroundStyle(AppColor.textPrimary)
        }
        .frame(width: 64, height: 64)
    }

    private var appearanceGroup: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionHeader("APPEARANCE")
            glassCard(padding: 0, radius: Radius.listGroupCard) {
                AppearanceSegmented(value: $appearance)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
            }
        }
    }

    private var signOutGroup: some View {
        glassCard(padding: 0, radius: Radius.listGroupCard) {
            Button(action: handleSignOutTap) {
                Text("Sign out")
                    .font(.system(size: 17, weight: .semibold, design: .default))
                    .kerning(-0.43)
                    .foregroundStyle(AppColor.destructive)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 16)
                    .contentShape(Rectangle())
                    .opacity(buttonsDisabled ? 0.5 : 1.0)
            }
            .buttonStyle(SignOutRowPressStyle())
            .disabled(buttonsDisabled)
        }
    }

    #if DEBUG
    private var debugGroup: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionHeader("DEBUG")
            glassCard(padding: 0, radius: Radius.listGroupCard) {
                Button(action: handleResetTap) {
                    Text(isResetting ? "Resetting…" : "Reset onboarding")
                        .font(.system(size: 17, weight: .regular, design: .default))
                        .kerning(-0.43)
                        .foregroundStyle(AppColor.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 16)
                        .contentShape(Rectangle())
                        .opacity(buttonsDisabled ? 0.5 : 1.0)
                }
                .buttonStyle(.plain)
                .disabled(buttonsDisabled)
            }
        }
    }
    #endif

    private func sectionHeader(_ text: String) -> some View {
        Text(text)
            .font(AppFont.footnote)
            .kerning(0.5)
            .foregroundStyle(AppColor.textSecondary)
            .padding(.horizontal, 16)
            .padding(.bottom, 0)
    }

    private func glassCard(
        padding: CGFloat,
        radius: CGFloat,
        @ViewBuilder content: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .padding(padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(glassSurface(radius: radius))
        .directionalBevel(
            cornerRadius: radius,
            highlight: AppColor.borderGlass,
            shadow: AppColor.borderGlassDark
        )
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    private func glassSurface(radius: CGFloat) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(.ultraThinMaterial)
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(AppColor.bgElevated)
        }
    }

    private var buttonsDisabled: Bool {
        #if DEBUG
        return phase == .signingOut || isResetting
        #else
        return phase == .signingOut
        #endif
    }

    private var displayName: String {
        let candidate = user?.displayName?.trimmingCharacters(in: .whitespacesAndNewlines)
            ?? auth.displayName?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let candidate, !candidate.isEmpty {
            return candidate
        }
        return "You"
    }

    private var usernameHandle: String {
        if let raw = user?.username?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty {
            return "@\(raw)"
        }
        return "@you"
    }

    private var initials: String {
        let parts = displayName
            .split(separator: " ", omittingEmptySubsequences: true)
            .prefix(2)
        let letters = parts.compactMap { $0.first.map(String.init) }
        let joined = letters.joined().uppercased()
        return joined.isEmpty ? "Y" : joined
    }

    private func handleSignOutTap() {
        guard !buttonsDisabled else { return }
        Self.logger.info("[Profile] signOut tap uid=\(uid, privacy: .private)")
        signOutTapCount &+= 1
        showSignOutConfirm = true
    }

    private func confirmSignOut() {
        Self.logger.info("[Profile] signOut confirmed uid=\(uid, privacy: .private)")
        phase = .signingOut
        Task {
            do {
                try await auth.signOut()
                Self.logger.notice("[Profile] signOut success uid=\(uid, privacy: .private)")
            } catch {
                Self.logger
                    .error(
                        "[Profile] signOut failed: \(error.localizedDescription, privacy: .public)"
                    )
                phase = .failed(message: friendlyMessage(for: error))
            }
        }
    }

    #if DEBUG
    private func handleResetTap() {
        guard !buttonsDisabled else { return }
        isResetting = true
        Self.logger.info("[Profile] reset onboarding tap uid=\(uid, privacy: .private)")
        Task {
            do {
                try await profileRepo.resetUserData(uid: uid)
                Self.logger.notice("[Profile] reset purge success — signing out")
                try await auth.signOut()
                Self.logger.notice("[Profile] reset full flow success")
            } catch {
                Self.logger
                    .error("[Profile] reset failed: \(error.localizedDescription, privacy: .public)")
                isResetting = false
            }
        }
    }
    #endif

    private func friendlyMessage(for error: Error) -> String {
        if case let AuthError.underlying(underlying) = error {
            return underlying.localizedDescription
        }
        return error.localizedDescription
    }
}

private enum SignOutPhase: Equatable {

    case idle
    case signingOut
    case failed(message: String)

    var errorMessage: String? {
        if case let .failed(message) = self { return message }
        return nil
    }
}

private struct SignOutRowPressStyle: ButtonStyle {

    private static let pressDuration: Double = 0.14
    private static let pressedOpacity: Double = 0.6

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? Self.pressedOpacity : 1.0)
            .animation(AppMotion.ease(duration: Self.pressDuration), value: configuration.isPressed)
    }
}
