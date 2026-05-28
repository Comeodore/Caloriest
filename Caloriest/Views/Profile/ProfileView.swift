import CaloriestShared
import OSLog
import SwiftUI

struct ProfileView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Profile")

    let uid: String

    @Environment(AuthCoordinator.self) private var auth
    @AppStorage("appearance") private var appearance: String = "system"

    @State private var user: AppUser?
    @State private var phase: SignOutPhase = .idle
    @State private var signOutTapCount: Int = 0
    @State private var showSignOutConfirm: Bool = false
    @State private var deletePhase: DeleteAccountPhase = .idle
    @State private var showDeleteConfirm: Bool = false
    @State private var deleteAccountTapCount: Int = 0

    private let profileRepo = ProfileRepository()

    var body: some View {
        scrollContent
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
                    guard deletePhase != .deleting else { continue }
                    user = next
                }
                Self.logger.info("[Profile] task.detach observeUser uid=\(uid, privacy: .private)")
            }
            .sensoryFeedback(.impact(weight: .medium), trigger: signOutTapCount)
            .sensoryFeedback(.impact(weight: .medium), trigger: deleteAccountTapCount)
            .modifier(profileAlerts)
    }

    private var scrollContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                largeTitle

                identityCard
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 16)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier(AccessibilityID.Profile.identityCard)

                appearanceGroup
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier(AccessibilityID.Profile.appearanceSegmented)

                signOutGroup
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)

                deleteAccountGroup
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
            }
            .padding(.bottom, 46)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Profile.view)
    }

    private var profileAlerts: ProfileAlertsModifier {
        ProfileAlertsModifier(
            showSignOutConfirm: $showSignOutConfirm,
            showDeleteConfirm: $showDeleteConfirm,
            phase: $phase,
            deletePhase: $deletePhase,
            confirmSignOut: confirmSignOut,
            confirmDeleteAccount: confirmDeleteAccount
        )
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
            .accessibilityIdentifier(AccessibilityID.Profile.signOutButton)
        }
    }

    private var deleteAccountGroup: some View {
        glassCard(padding: 0, radius: Radius.listGroupCard) {
            Button(action: handleDeleteAccountTap) {
                Text("Delete account")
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
        phase == .signingOut || deletePhase == .deleting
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
        let raw = user?.username.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !raw.isEmpty {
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

    private func handleDeleteAccountTap() {
        guard !buttonsDisabled else { return }
        Self.logger.info("[Profile] deleteAccount tap uid=\(uid, privacy: .private)")
        deleteAccountTapCount &+= 1
        showDeleteConfirm = true
    }

    private func confirmDeleteAccount() {
        Self.logger.info("[Profile] deleteAccount confirmed uid=\(uid, privacy: .private)")
        deletePhase = .deleting
        Task {
            do {
                try await auth.deleteAccount()
                Self.logger.notice("[Profile] deleteAccount success uid=\(uid, privacy: .private)")
            } catch AuthError.cancelled {
                Self.logger.info("[Profile] deleteAccount cancelled during re-auth")
                deletePhase = .idle
            } catch {
                Self.logger
                    .error(
                        "[Profile] deleteAccount failed: \(error.localizedDescription, privacy: .public)"
                    )
                deletePhase = .failed(message: friendlyMessage(for: error))
            }
        }
    }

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

private enum DeleteAccountPhase: Equatable {

    case idle
    case deleting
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

private struct ProfileAlertsModifier: ViewModifier {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Profile")

    @Binding var showSignOutConfirm: Bool
    @Binding var showDeleteConfirm: Bool
    @Binding var phase: SignOutPhase
    @Binding var deletePhase: DeleteAccountPhase

    let confirmSignOut: () -> Void
    let confirmDeleteAccount: () -> Void

    func body(content: Content) -> some View {
        content
            .alert(
                "Sign out?",
                isPresented: $showSignOutConfirm
            ) {
                Button("Sign out", role: .destructive, action: confirmSignOut)
                Button("Cancel", role: .cancel) {
                    Self.logger.info("[Profile] signOut cancelled at confirmation")
                }
            }
            .alert(
                "Delete account?",
                isPresented: $showDeleteConfirm
            ) {
                Button("Delete account", role: .destructive, action: confirmDeleteAccount)
                Button("Cancel", role: .cancel) {
                    Self.logger.info("[Profile] deleteAccount cancelled at confirmation")
                }
            } message: {
                Text("This permanently deletes your account and all your data. This action cannot be undone.")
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
            .alert(
                "Couldn't delete account",
                isPresented: Binding(
                    get: { if case .failed = deletePhase { true } else { false } },
                    set: { if !$0 { deletePhase = .idle } }
                ),
                presenting: deletePhase.errorMessage
            ) { _ in
                Button("OK", role: .cancel) { deletePhase = .idle }
            } message: { message in
                Text(message)
            }
    }
}
