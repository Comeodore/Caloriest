import CaloriestShared
import OSLog
import SwiftUI

struct MainTabView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "App.Lifecycle")

    let uid: String

    @Environment(AuthCoordinator.self) private var auth
    @State private var selected: MainTab = .calories

    var body: some View {
        ZStack {
            OnbBackground()
                .ignoresSafeArea()

            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .safeAreaInset(edge: .bottom) {
                    CaloriestTabBar(selected: $selected)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 4)
                }

            if auth.isDeletingAccount {
                deletingOverlay
                    .transition(.opacity)
            }
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.backdropFade), value: auth.isDeletingAccount)
        .onAppear {
            Self.logger.info("[App] MainTab.appear uid=\(uid, privacy: .private)")
        }
        .onDisappear {
            Self.logger.info("[App] MainTab.disappear")
        }
        .onChange(of: selected) { _, newValue in
            Self.logger.info("[App] MainTab.tabChange: \(newValue.rawValue, privacy: .public)")
        }
    }

    @ViewBuilder
    private var content: some View {
        switch selected {
        case .calories:
            CaloriesView(uid: uid)
        case .profile:
            ProfileView(uid: uid)
        }
    }

    private var deletingOverlay: some View {
        ZStack {
            Rectangle()
                .fill(.thinMaterial)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                ProgressView()
                    .controlSize(.large)
                    .tint(AppColor.textPrimary)
                Text("Deleting account…")
                    .font(AppFont.subhead)
                    .foregroundStyle(AppColor.textSecondary)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Deleting account"))
    }
}
