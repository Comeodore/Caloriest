import CaloriestShared
import FirebaseFirestore
import OSLog
import SwiftUI

struct MainTabView: View {

    private static let logger: Logger = .caloriest(.appLifecycle)

    let uid: String
    let freshlyOnboarded: Bool
    let onDiaryReady: () -> Void

    @Environment(AuthCoordinator.self) private var auth
    @FirestoreQuery private var dishes: [Dish]
    @State private var selected: MainTab = .calories

    init(uid: String, freshlyOnboarded: Bool = false, onDiaryReady: @escaping () -> Void = {}) {
        self.uid = uid
        self.freshlyOnboarded = freshlyOnboarded
        self.onDiaryReady = onDiaryReady
        self._dishes = FirestoreQuery(
            collectionPath: "users/\(uid)/dishes",
            predicates: [.order(by: "name", descending: false)]
        )
    }

    var body: some View {
        ZStack {
            tabView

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
    private var tabView: some View {
        if #available(iOS 18.0, *) {
            TabView(selection: $selected) {
                Tab(MainTab.calories.label, systemImage: caloriesSymbol, value: MainTab.calories) {
                    tabContent(CaloriesView(uid: uid, freshlyOnboarded: freshlyOnboarded, onDiaryReady: onDiaryReady))
                }
                Tab(MainTab.recipes.label, systemImage: recipesSymbol, value: MainTab.recipes) {
                    tabContent(RecipesTabView(uid: uid, dishes: dishes))
                }
                Tab(MainTab.profile.label, systemImage: profileSymbol, value: MainTab.profile) {
                    tabContent(ProfileView(uid: uid))
                }
            }
            .tint(AppColor.accentSystem)
            .modifier(TabBarMinimizeOnScroll())
        } else {
            TabView(selection: $selected) {
                tabContent(CaloriesView(uid: uid, freshlyOnboarded: freshlyOnboarded, onDiaryReady: onDiaryReady))
                    .tag(MainTab.calories)
                    .tabItem {
                        Label(MainTab.calories.label, systemImage: caloriesSymbol)
                    }
                tabContent(RecipesTabView(uid: uid, dishes: dishes))
                    .tag(MainTab.recipes)
                    .tabItem {
                        Label(MainTab.recipes.label, systemImage: recipesSymbol)
                    }
                tabContent(ProfileView(uid: uid))
                    .tag(MainTab.profile)
                    .tabItem {
                        Label(MainTab.profile.label, systemImage: profileSymbol)
                    }
            }
            .tint(AppColor.accentSystem)
        }
    }

    private func tabContent(_ screen: some View) -> some View {
        screen
            .background(OnbBackground().ignoresSafeArea())
    }

    private var caloriesSymbol: String {
        selected == .calories ? "flame.fill" : "flame"
    }

    private var recipesSymbol: String {
        selected == .recipes ? "book.pages.fill" : "book.pages"
    }

    private var profileSymbol: String {
        selected == .profile ? "person.crop.circle.fill" : "person.crop.circle"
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

private struct TabBarMinimizeOnScroll: ViewModifier {

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.tabBarMinimizeBehavior(.onScrollDown)
        } else {
            content
        }
    }
}
