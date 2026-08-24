import FirebaseFirestore
import SwiftUI

struct MainTabView: View {

    let uid: String
    let user: AppUser?
    let freshlyOnboarded: Bool
    let onDiaryReady: () -> Void

    @Environment(AuthCoordinator.self) private var auth
    @Environment(LaunchCoordinator.self) private var launch
    @Environment(NotificationRouter.self) private var notifications
    @FirestoreQuery private var dishes: [Dish]
    @State private var selected: MainTab = .calories
    @State private var topInset: CGFloat = 0
    @State private var recipeDetailPresented = false

    init(
        uid: String,
        user: AppUser? = nil,
        freshlyOnboarded: Bool = false,
        onDiaryReady: @escaping () -> Void = {}
    ) {
        self.uid = uid
        self.user = user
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

            if !launch.overlayDismissed {
                prewarmLayer
            }

            if auth.isDeletingAccount {
                deletingOverlay
                    .transition(.opacity)
            }
        }
        .background {
            GeometryReader { geo in
                Color.clear
                    .onAppear { topInset = geo.safeAreaInsets.top }
                    .onChange(of: geo.safeAreaInsets.top) { _, newValue in topInset = newValue }
            }
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.backdropFade), value: auth.isDeletingAccount)
        .onAppear { routeWeighInRequestIfNeeded() }
        .onChange(of: notifications.weighInRequested) { _, _ in routeWeighInRequestIfNeeded() }
    }

    @ViewBuilder
    private var tabView: some View {
        if #available(iOS 18.0, *) {
            TabView(selection: $selected) {
                Tab(MainTab.calories.label, systemImage: caloriesSymbol, value: MainTab.calories) {
                    tabContent(CaloriesView(uid: uid, freshlyOnboarded: freshlyOnboarded, onDiaryReady: onDiaryReady))
                }
                Tab(MainTab.weight.label, systemImage: weightSymbol, value: MainTab.weight) {
                    tabContent(WeightView(uid: uid))
                }
                Tab(MainTab.recipes.label, systemImage: recipesSymbol, value: MainTab.recipes) {
                    recipesTab
                }
                Tab(MainTab.profile.label, systemImage: profileSymbol, value: MainTab.profile) {
                    tabContent(ProfileView(uid: uid, user: user))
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
                tabContent(WeightView(uid: uid))
                    .tag(MainTab.weight)
                    .tabItem {
                        Label(MainTab.weight.label, systemImage: weightSymbol)
                    }
                recipesTab
                    .tag(MainTab.recipes)
                    .tabItem {
                        Label(MainTab.recipes.label, systemImage: recipesSymbol)
                    }
                tabContent(ProfileView(uid: uid, user: user))
                    .tag(MainTab.profile)
                    .tabItem {
                        Label(MainTab.profile.label, systemImage: profileSymbol)
                    }
            }
            .tint(AppColor.accentSystem)
        }
    }

    private var prewarmLayer: some View {
        ZStack {
            tabContent(WeightView(uid: uid, prewarm: true))
            tabContent(RecipesTabView(uid: uid, dishes: dishes, prewarm: true))
            tabContent(ProfileView(uid: uid, user: user))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .opacity(0)
        .allowsHitTesting(false)
    }

    private func tabContent(_ screen: some View, topScrim: Bool = true) -> some View {
        screen
            .background(OnbBackground().ignoresSafeArea())
            .modifier(TopEdgeBlur(topInset: topInset, active: topScrim))
    }

    private var recipesTab: some View {
        tabContent(
            RecipesTabView(uid: uid, dishes: dishes, onDetailPresented: handleRecipeDetailPresented),
            topScrim: !recipeDetailPresented
        )
    }

    private var caloriesSymbol: String {
        selected == .calories ? "flame.fill" : "flame"
    }

    private var weightSymbol: String {
        "figure"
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
    }

    private func routeWeighInRequestIfNeeded() {
        guard notifications.weighInRequested else { return }
        selected = .weight
        notifications.clearWeighIn()
    }

    private func handleRecipeDetailPresented(_ presented: Bool) {
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.backdropFade)) {
            recipeDetailPresented = presented
        }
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

private struct TopEdgeBlur: ViewModifier {

    let topInset: CGFloat
    var active: Bool = true

    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if active {
                TopBarScrim(topInset: topInset)
            }
        }
    }
}
