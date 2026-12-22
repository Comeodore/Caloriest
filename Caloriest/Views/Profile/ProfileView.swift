import FirebaseFirestore
import OSLog
import SwiftUI

struct ProfileView: View {

    private static let logger: Logger = .caloriest(.profile)

    let uid: String
    let user: AppUser?

    @Environment(AuthCoordinator.self) private var auth
    @Environment(DayClock.self) private var dayClock
    @AppStorage("appearance") private var appearance: String = "system"

    @FirestoreQuery private var profiles: [PrivateProfile]
    @FirestoreQuery private var latestWeights: [WeightEntry]

    @State private var phase: SignOutPhase = .idle
    @State private var signOutTapCount: Int = 0
    @State private var showSignOutConfirm: Bool = false
    @State private var showUnsentChanges: Bool = false
    @State private var deletePhase: DeleteAccountPhase = .idle
    @State private var showDeleteConfirm: Bool = false
    @State private var deleteAccountTapCount: Int = 0
    @State private var editingDailyTarget: Bool = false
    @State private var editedSection: PlanEditorSheet.Section?

    init(uid: String, user: AppUser?) {
        self.uid = uid
        self.user = user
        self._profiles = FirestoreQuery(collectionPath: "users/\(uid)/private", decodingFailureStrategy: .ignore)
        self._latestWeights = FirestoreQuery(
            collectionPath: "users/\(uid)/weights",
            predicates: [
                .order(by: "updatedAt", descending: true),
                .limit(to: 1)
            ],
            decodingFailureStrategy: .ignore
        )
    }

    var body: some View {
        scrollContent
            .scrollIndicators(.hidden)
            .tabHeader("Profile")
            .sensoryFeedback(.impact(weight: .medium), trigger: signOutTapCount)
            .sensoryFeedback(.impact(weight: .medium), trigger: deleteAccountTapCount)
            .modifier(profileAlerts)
            .sheet(isPresented: $editingDailyTarget) {
                DailyTargetEditorView(uid: uid, viewModel: makeDailyTargetViewModel())
                    .presentationDetents([.large])
            }
            .sheet(item: $editedSection) { section in
                if let profile {
                    PlanEditorSheet(
                        uid: uid,
                        section: section,
                        viewModel: PlanEditorViewModel(profile: profile, weightKg: latestWeightKg)
                    )
                }
            }
    }

    private var scrollContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                accountCard

                section("APPEARANCE") { appearanceCard }

                if let profile, let latestWeightKg {
                    TargetReachedCard(uid: uid, profile: profile, weightKg: latestWeightKg)
                }

                section("MY PLAN") {
                    PlanCard(
                        profile: profile,
                        weightKg: latestWeightKg,
                        today: dayClock.today,
                        onEdit: { editedSection = $0 },
                        onEditDailyTarget: { editingDailyTarget = true }
                    )
                }

                aboutCard
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 46)
            .animation(AppMotion.ease(duration: AppMotion.Duration.disclosureGrid), value: profile?.goal)
        }
    }

    private var profileAlerts: ProfileAlertsModifier {
        ProfileAlertsModifier(
            showSignOutConfirm: $showSignOutConfirm,
            showUnsentChanges: $showUnsentChanges,
            showDeleteConfirm: $showDeleteConfirm,
            phase: $phase,
            deletePhase: $deletePhase,
            confirmSignOut: { confirmSignOut() },
            signOutAnyway: { confirmSignOut(losingUnsentChanges: true) },
            confirmDeleteAccount: confirmDeleteAccount
        )
    }

    private func section(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(AppFont.footnote)
                .kerning(0.5)
                .foregroundStyle(AppColor.textSecondary)
                .padding(.horizontal, 16)
            content()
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
                .font(AppFont.headline)
                .foregroundStyle(AppColor.textPrimary)
        }
        .frame(width: 40, height: 40)
    }

    private var appearanceCard: some View {
        GlassSurface(radius: Radius.listGroupCard) {
            SegmentedControl(
                [
                    ("system", String(localized: "Automatic")),
                    ("light", String(localized: "Light")),
                    ("dark", String(localized: "Dark"))
                ],
                selection: $appearance,
                labelKerning: -0.08,
                showsDividers: true
            )
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }

    private var accountCard: some View {
        GlassSurface(radius: Radius.listGroupCard) {
            HStack(spacing: 12) {
                avatarCircle
                Text(displayName)
                    .font(AppFont.headline)
                    .foregroundStyle(AppColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .redacted(reason: identityPending ? .placeholder : [])
            .animation(AppMotion.ease(duration: AppMotion.Duration.backdropFade), value: identityPending)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            HairlineSeparator()
                .padding(.leading, 16)

            Button(action: handleSignOutTap) {
                Text(phase == .signingOut ? "Signing out…" : "Sign out")
                    .font(AppFont.subhead)
                    .foregroundStyle(AppColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                    .padding(.horizontal, 16)
                    .contentShape(Rectangle())
                    .opacity(buttonsDisabled ? 0.5 : 1.0)
            }
            .buttonStyle(ListRowPressStyle())
            .disabled(buttonsDisabled)
        }
    }

    private var aboutCard: some View {
        GlassSurface(radius: Radius.listGroupCard) {
            LabeledContent {
                Text(appVersion)
                    .foregroundStyle(AppColor.textSecondary)
            } label: {
                Text("Version")
                    .foregroundStyle(AppColor.textPrimary)
            }
            .font(AppFont.subhead)
            .monospacedDigit()
            .padding(.horizontal, 16)
            .frame(minHeight: 48)

            HairlineSeparator()
                .padding(.leading, 16)

            deleteAccountButton
        }
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "–"
        let build = info?["CFBundleVersion"] as? String ?? "–"
        return "\(version) (\(build))"
    }

    private var deleteAccountButton: some View {
        Button(action: handleDeleteAccountTap) {
            Text(deletePhase == .deleting ? "Deleting your account…" : "Delete account")
                .font(AppFont.subhead)
                .foregroundStyle(AppColor.destructive)
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .padding(.horizontal, 16)
                .contentShape(Rectangle())
                .opacity(buttonsDisabled ? 0.5 : 1.0)
        }
        .buttonStyle(ListRowPressStyle())
        .disabled(buttonsDisabled)
    }

    private var profile: PrivateProfile? {
        profiles.first
    }

    private var latestWeightKg: Double? {
        latestWeights.first?.kg
    }

    private var dailyTargetInputs: DailyTarget.Inputs? {
        guard let profile, let latestWeightKg else { return nil }
        return DailyTarget.Inputs(profile: profile, weightKg: latestWeightKg, today: dayClock.today)
    }

    private func makeDailyTargetViewModel() -> DailyTargetEditorViewModel {
        DailyTargetEditorViewModel(
            sex: profile?.sex ?? .preferNotToSay,
            macroSplit: profile?.macroSplit ?? MacroSplit.default,
            initialKcal: profile?.target(weightKg: latestWeightKg, on: dayClock.today)?.kcal ?? CaloriesView.fallbackDailyKcal,
            initialMacrosG: profile?.manualMacrosG,
            maintenanceKcal: dailyTargetInputs.map(DailyTarget.maintenanceKcal),
            calculatedKcal: dailyTargetInputs.map(DailyTarget.kcal),
            isManual: profile?.manualDailyKcal != nil
        )
    }

    private var buttonsDisabled: Bool {
        phase == .signingOut || deletePhase == .deleting
    }

    private var identityPending: Bool {
        user == nil
    }

    private var displayName: String {
        let candidate = user?.displayName?.trimmingCharacters(in: .whitespacesAndNewlines)
            ?? auth.displayName?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let candidate, !candidate.isEmpty {
            return candidate
        }
        return String(localized: "You")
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
        signOutTapCount &+= 1
        showSignOutConfirm = true
    }

    private func confirmSignOut(losingUnsentChanges: Bool = false) {
        phase = .signingOut
        Task {
            do {
                try await auth.signOut(losingUnsentChanges: losingUnsentChanges)
            } catch AuthError.unsentChanges {
                phase = .idle
                showUnsentChanges = true
            } catch {
                Self.logger
                    .error(
                        "[Profile] signOut failed: \(error.localizedDescription, privacy: .public)"
                    )
                phase = .failed(message: String(localized: "Something went wrong. Try again."))
            }
        }
    }

    private func handleDeleteAccountTap() {
        guard !buttonsDisabled else { return }
        deleteAccountTapCount &+= 1
        showDeleteConfirm = true
    }

    private func confirmDeleteAccount() {
        deletePhase = .deleting
        Task {
            do {
                try await auth.deleteAccount(uid: uid)
            } catch {
                deletePhase = .failed(message: (error as? AccountDeletionError ?? .unfinished).message)
            }
        }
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

struct ListRowPressStyle: ButtonStyle {

    private static let pressDuration: Double = 0.14
    private static let pressedOpacity: Double = 0.6

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .pressTransform(
                isPressed: configuration.isPressed,
                restingOpacity: 1.0,
                pressedOpacity: Self.pressedOpacity,
                pressedScale: 1.0,
                duration: Self.pressDuration
            )
    }
}

private struct ProfileAlertsModifier: ViewModifier {

    @Binding var showSignOutConfirm: Bool
    @Binding var showUnsentChanges: Bool
    @Binding var showDeleteConfirm: Bool
    @Binding var phase: SignOutPhase
    @Binding var deletePhase: DeleteAccountPhase

    let confirmSignOut: () -> Void
    let signOutAnyway: () -> Void
    let confirmDeleteAccount: () -> Void

    func body(content: Content) -> some View {
        content
            .alert(
                "Sign out?",
                isPresented: $showSignOutConfirm
            ) {
                Button("Sign out", role: .destructive, action: confirmSignOut)
                Button("Cancel", role: .cancel) {}
            }
            .unsentChangesAlert(isPresented: $showUnsentChanges, signOutAnyway: signOutAnyway)
            .alert(
                "Delete account?",
                isPresented: $showDeleteConfirm
            ) {
                Button("Delete account", role: .destructive, action: confirmDeleteAccount)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently deletes your account and all your data. Google will ask you to sign in first.")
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
                "Account not deleted",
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
