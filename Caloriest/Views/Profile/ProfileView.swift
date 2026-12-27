import OSLog
import SwiftUI

struct ProfileView: View {

    private static let logger: Logger = .caloriest(.profile)

    let uid: String

    @Environment(AuthCoordinator.self) private var auth
    @Environment(DayClock.self) private var dayClock
    @AppStorage("appearance") private var appearance: String = "system"

    @Stored(.profile) private var profile: PrivateProfile?
    @Stored(.latestWeight) private var latestWeight: WeightEntry?

    @State private var phase: SignOutPhase = .idle
    @State private var signOutTapCount: Int = 0
    @State private var showSignOutConfirm: Bool = false
    @State private var showUnsentChanges: Bool = false
    @State private var deletePhase: DeleteAccountPhase = .idle
    @State private var showDeleteConfirm: Bool = false
    @State private var deleteAccountTapCount: Int = 0
    @State private var editor: ProfileEditor?

    var body: some View {
        scrollContent
            .scrollIndicators(.hidden)
            .tabHeader("Profile")
            .sensoryFeedback(.impact(weight: .medium), trigger: signOutTapCount)
            .sensoryFeedback(.impact(weight: .medium), trigger: deleteAccountTapCount)
            .modifier(profileAlerts)
            .sheet(item: $editor) { editor in
                editorSheet(editor)
                    .id(editor.id)
            }
    }

    @ViewBuilder
    private func editorSheet(_ editor: ProfileEditor) -> some View {
        switch editor.content {
        case let .plan(section, viewModel):
            PlanEditorSheet(uid: uid, section: section, vm: viewModel)
        case let .dailyTarget(viewModel):
            DailyTargetEditorView(uid: uid, viewModel: viewModel)
        }
    }

    private var scrollContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                section("Appearance") { appearanceCard }

                if let profile, let latestWeightKg {
                    TargetReachedCard(uid: uid, profile: profile, weightKg: latestWeightKg)
                }

                section("My plan") {
                    PlanCard(
                        profile: profile,
                        weightKg: latestWeightKg,
                        today: dayClock.today,
                        onEdit: editPlan,
                        onEditDailyTarget: { editor = ProfileEditor(content: .dailyTarget(makeDailyTargetViewModel())) }
                    )
                }

                section("Account") { accountCard }

                deleteAccountCard

                versionNote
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
                .eyebrowStyle()
                .padding(.horizontal, 16)
            content()
        }
    }

    private var appearanceCard: some View {
        GlassSurface(radius: Radius.card) {
            SegmentedControl(
                [
                    ("system", String(localized: "Automatic")),
                    ("light", String(localized: "Light")),
                    ("dark", String(localized: "Dark"))
                ],
                selection: $appearance
            )
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }

    private var accountCard: some View {
        GlassSurface(radius: Radius.card) {
            if let displayName {
                LabeledContent {
                    Text(displayName)
                        .foregroundStyle(AppColor.textSecondary)
                        .multilineTextAlignment(.trailing)
                } label: {
                    Text("Name")
                        .foregroundStyle(AppColor.textPrimary)
                }
                .font(AppFont.subhead)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(minHeight: 48)

                HairlineSeparator()
                    .padding(.leading, 16)
            }

            accountAction(
                phase == .signingOut ? "Signing out…" : "Sign out",
                color: AppColor.textLink,
                action: handleSignOutTap
            )
        }
    }

    private var deleteAccountCard: some View {
        GlassSurface(radius: Radius.card) {
            accountAction(
                deletePhase == .deleting ? "Deleting your account…" : "Delete account",
                color: AppColor.destructive,
                action: handleDeleteAccountTap
            )
        }
    }

    private func accountAction(
        _ title: LocalizedStringKey,
        color: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(AppFont.headline)
                .foregroundStyle(color)
                .frame(maxWidth: .infinity, minHeight: 52)
                .padding(.horizontal, 16)
                .contentShape(Rectangle())
                .opacity(buttonsDisabled ? 0.5 : 1.0)
        }
        .buttonStyle(.rowHighlight)
        .disabled(buttonsDisabled)
    }

    private var versionNote: some View {
        Text("Version \(appVersion)")
            .font(AppFont.footnote)
            .monospacedDigit()
            .foregroundStyle(AppColor.textSecondary)
            .frame(maxWidth: .infinity)
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "–"
        let build = info?["CFBundleVersion"] as? String ?? "–"
        return "\(version) (\(build))"
    }

    private var latestWeightKg: Double? {
        latestWeight?.kg
    }

    private var dailyTargetInputs: DailyTarget.Inputs? {
        guard let profile, let latestWeightKg else { return nil }
        return DailyTarget.Inputs(profile: profile, weightKg: latestWeightKg, today: dayClock.today)
    }

    private func editPlan(_ section: PlanEditorSheet.Section) {
        guard let profile else { return }
        editor = .plan(section, profile: profile, weightKg: latestWeightKg)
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

    private var displayName: String? {
        profile?.displayName?.trimmedNonEmpty ?? auth.displayName?.trimmedNonEmpty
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
                deletePhase = .failed(message: (error as? AccountDeletionError ?? .notDeleted).message)
            }
        }
    }
}

struct ProfileEditor: Identifiable {

    enum Content {
        case plan(PlanEditorSheet.Section, PlanEditorViewModel)
        case dailyTarget(DailyTargetEditorViewModel)
    }

    let id = UUID()
    let content: Content

    static func plan(
        _ section: PlanEditorSheet.Section,
        profile: PrivateProfile,
        weightKg: Double?
    ) -> ProfileEditor {
        ProfileEditor(content: .plan(section, PlanEditorViewModel(profile: profile, weightKg: weightKg)))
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
                Text("This permanently deletes your account and all your data. Apple may ask you to confirm first.")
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
