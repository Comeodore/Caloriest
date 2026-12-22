import FirebaseFirestore
import SwiftUI

struct RecipesTabView: View {

    let uid: String
    let dishes: [Dish]
    var prewarm: Bool = false

    var body: some View {
        if prewarm {
            RecipesTabPrewarmBody(dishes: dishes)
        } else {
            RecipesTabBody(uid: uid, dishes: dishes)
        }
    }
}

private struct RecipesTabPrewarmBody: View {

    let dishes: [Dish]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    RecipeFieldLabel(String(localized: "Your recipes"))
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                    GlassSurface(radius: Radius.recipeListCard, padding: 0) {
                        VStack(spacing: 0) {
                            ForEach(dishes.prefix(3), id: \.id) { dish in
                                RecipeRow(dish: dish, onOpen: {}, onDelete: {})
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
            .tabHeader("Recipes") {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("New recipe", systemImage: "plus") {}
                }
            }
        }
    }
}

private struct RecipesTabBody: View {

    let uid: String
    let dishes: [Dish]

    @FirestoreQuery private var ingredientHistory: [Ingredient]
    @FirestoreQuery private var foods: [Food]

    @State private var path: [RecipeRoute] = []
    @State private var deletionCoordinator = RecipeDeletionCoordinator()
    @State private var picks = IngredientPicks()
    @State private var selectionMode: Bool = false
    @State private var selectedDishIDs: Set<String> = []
    @State private var shareViewModel: RecipeShareViewModel?
    @State private var toastMessage: String?
    @State private var draftKeeper: RecipeDraftKeeper
    @State private var waitingDraft: RecipeDraftViewModel?

    private let dishRepository = RepositoryFactory.dishRepository()

    init(uid: String, dishes: [Dish]) {
        self.uid = uid
        self.dishes = dishes
        self._draftKeeper = State(initialValue: RecipeDraftKeeper(store: RecipeDraftStore(uid: uid)))
        self._ingredientHistory = FirestoreQuery(
            collectionPath: "users/\(uid)/ingredients",
            predicates: [
                .order(by: "lastUsedAt", descending: true),
                .limit(to: 50)
            ],
            decodingFailureStrategy: .ignore
        )
        self._foods = FirestoreQuery(
            collectionPath: "users/\(uid)/foods",
            predicates: [.order(by: "name")],
            decodingFailureStrategy: .ignore
        )
    }

    var body: some View {
        NavigationStack(path: $path) {
            rootContent
                .navigationDestination(for: RecipeRoute.self) { route in
                    destination(for: route)
                }
        }
        .toolbar(path.isEmpty ? .visible : .hidden, for: .tabBar)
        .onAppear { draftKeeper.reload() }
        .sheet(item: $shareViewModel) { viewModel in
            RecipeShareOptionsSheet(viewModel: viewModel, uid: uid) {
                handleShareCompleted()
            }
        }
        .keepsRecipeDraft(path.lazy.compactMap(\.startedDraft).first, in: draftKeeper)
        .unfinishedRecipeAlert(keeper: draftKeeper, waiting: $waitingDraft, onOpen: openBuilder)
    }

    private var visibleDishes: [Dish] {
        dishes.filter { dish in
            guard let id = dish.id else { return true }
            return deletionCoordinator.pending[id] == nil
        }
    }

    private var rootContent: some View {
        ScrollView {
            if !visibleDishes.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    unfinishedRecipe
                    listContent
                }
                .padding(.bottom, 4)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    unfinishedRecipe
                    emptyState
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .containerRelativeFrame(.vertical, alignment: .top)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .tabHeader {
            Text("Recipes")
                .opacity(builderCoversList ? 0 : 1)
                .animation(titleReturn, value: builderCoversList)
        } actions: {
            if !builderCoversList {
                headerActions
            }
        }
        .overlay(alignment: .bottom) {
            undoToastOverlay
                .padding(.bottom, 12)
        }
        .overlay(alignment: .bottom) {
            sendBarOverlay
                .padding(.bottom, 16)
        }
        .overlay(alignment: .top) {
            toastOverlay
                .padding(.top, 8)
        }
    }

    @ViewBuilder
    private var unfinishedRecipe: some View {
        if !selectionMode, let draft = draftKeeper.unfinished {
            UnfinishedRecipeCard(
                draft: draft,
                onContinue: handleContinueUnfinished,
                onDiscard: handleDiscardUnfinished
            )
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .transition(.opacity)
        }
    }

    private var builderCoversList: Bool {
        path.first?.startedDraft != nil
    }

    private var titleReturn: Animation? {
        guard !builderCoversList else { return nil }
        return AppMotion.ease(duration: AppMotion.Duration.segmentedThumb).delay(AppMotion.Duration.segmentedThumb)
    }

    private var headerActions: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            if selectionMode {
                Button("Cancel", action: exitSelectionMode)
            } else {
                if !visibleDishes.isEmpty {
                    Button("Share recipes", systemImage: "square.and.arrow.up", action: enterSelectionMode)
                }
                Button("New recipe", systemImage: "plus", action: handleNewRecipe)
            }
        }
    }

    private var listContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            RecipeFieldLabel(selectionMode ? String(localized: "Select to share") : String(localized: "Your recipes"))
                .contentTransition(.opacity)
                .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: selectionMode)
                .padding(.top, 8)
            GlassSurface(radius: Radius.recipeListCard, padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(visibleDishes.enumerated()), id: \.element.id) { index, dish in
                        RecipeRow(
                            dish: dish,
                            onOpen: { handleOpen(dish) },
                            onDelete: { handleDeleteRequest(dish) },
                            onEdit: { handleEditRequest(dish) },
                            onShare: { handleShare(dish) },
                            onToggleSelect: { toggleSelection(dish) },
                            selectionMode: selectionMode,
                            selected: isSelected(dish)
                        )
                        .hairlineBelow(index < visibleDishes.count - 1)
                    }
                }
                .animation(
                    AppMotion.ease(duration: AppMotion.Duration.rowCollapse),
                    value: visibleDishes.map(\.id)
                )
                .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: selectionMode)
                .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: selectedDishIDs)
            }
        }
        .padding(.horizontal, 16)
    }

    private var emptyState: some View {
        VStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(AppColor.accentWarn.opacity(0.14))
                .frame(width: 60, height: 60)
                .overlay(
                    Image(systemName: "fork.knife")
                        .font(.system(size: 30, weight: .medium))
                        .foregroundStyle(AppColor.accentWarn)
                )
                .padding(.bottom, 12)
            Text("No recipes yet")
                .font(AppFont.headline)
                .kerning(-0.43)
                .foregroundStyle(AppColor.textPrimary)
            Text("Cook something once, log it forever.")
                .font(AppFont.secondaryNote)
                .kerning(-0.08)
                .foregroundStyle(AppColor.textSecondary)
                .multilineTextAlignment(.center)
            emptyStateCTA
                .padding(.top, 20)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 32)
    }

    private var emptyStateCTA: some View {
        Button(action: handleNewRecipe) {
            HStack(spacing: 6) {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(AppColor.textOnAccent)
                Text("New recipe")
                    .font(AppFont.headline)
                    .kerning(-0.43)
            }
            .foregroundStyle(AppColor.textOnAccent)
            .frame(minHeight: 44)
            .padding(.horizontal, 20)
        }
        .buttonStyle(EmptyStateCTAPressStyle())
    }

    private var undoToastOverlay: some View {
        ZStack {
            if !selectionMode, let pending = deletionCoordinator.visibleToast {
                UndoToastPlate(
                    message: String(localized: "Deleted “\(pending.dishName)”")
                ) {
                    handleUndoDelete(pending)
                }
                .id(pending.id)
                .transition(
                    .offset(y: 20)
                        .combined(with: .scale(scale: 0.97))
                        .combined(with: .opacity)
                )
            }
        }
        .frame(maxWidth: .infinity)
        .animation(
            AppMotion.standard(duration: AppMotion.Duration.undoPlateIn),
            value: deletionCoordinator.visibleToast?.id
        )
    }

    private var sendBarOverlay: some View {
        ZStack {
            if selectionMode, !selectedDishIDs.isEmpty {
                RecipeSendBar(count: selectedDishIDs.count) {
                    handleSend()
                }
                .transition(
                    .offset(y: 24)
                        .combined(with: .scale(scale: 0.96))
                        .combined(with: .opacity)
                )
            }
        }
        .frame(maxWidth: .infinity)
        .animation(
            AppMotion.standard(duration: AppMotion.Duration.undoPlateIn),
            value: selectedDishIDs.isEmpty
        )
    }

    private var toastOverlay: some View {
        ZStack {
            if let toastMessage {
                Text(toastMessage)
                    .font(AppFont.footnote)
                    .kerning(-0.08)
                    .foregroundStyle(AppColor.textOnAccent)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(
                        Capsule(style: .continuous)
                            .fill(AppColor.accentWarn)
                    )
                    .transition(.offset(y: -16).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity)
        .animation(AppMotion.standard(duration: AppMotion.Duration.toastIn), value: toastMessage)
    }

    private func isSelected(_ dish: Dish) -> Bool {
        guard let id = dish.id else { return false }
        return selectedDishIDs.contains(id)
    }

    @ViewBuilder
    private func destination(for route: RecipeRoute) -> some View {
        switch route {
        case let .detail(dishId):
            RecipeDetailView(
                dish: visibleDishes.first { $0.id == dishId },
                uid: uid,
                onEdit: { handleEditFromDetail(dishId: dishId) },
                onShare: { handleShareFromDetail(dishId: dishId) },
                onMissing: { handleDetailMissing(dishId: dishId) }
            )
        default:
            RecipeBuilderDestination(
                route: route,
                uid: uid,
                history: ingredientHistory,
                foods: foods,
                path: $path,
                picks: $picks,
                onClose: handleCloseBuilder,
                onSave: handleSave
            )
        }
    }

    private func push(_ route: RecipeRoute) {
        path.append(route)
    }

    private func openBuilder(_ draft: RecipeDraftViewModel) {
        push(.nameStep(draft))
    }

    private func startBuilder(_ draft: RecipeDraftViewModel) {
        draftKeeper.reload()
        guard draftKeeper.unfinished == nil else {
            waitingDraft = draft
            return
        }
        openBuilder(draft)
    }

    private func handleContinueUnfinished() {
        Task {
            await draftKeeper.refresh()
            guard path.isEmpty else { return }
            guard let draft = draftKeeper.resume() else {
                presentToast(String(localized: "This recipe was deleted."))
                return
            }
            openBuilder(draft)
        }
    }

    private func handleDiscardUnfinished() {
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) {
            _ = draftKeeper.discard()
        }
    }

    private func handleNewRecipe() {
        guard path.isEmpty else { return }
        startBuilder(RecipeDraftViewModel())
    }

    private func handleOpen(_ dish: Dish) {
        guard path.isEmpty, let dishId = dish.id else { return }
        push(.detail(dishId: dishId))
    }

    private func handleEditRequest(_ dish: Dish) {
        guard path.isEmpty else { return }
        startBuilder(RecipeDraftViewModel(dish: dish))
    }

    private func handleEditFromDetail(dishId: String) {
        guard path.count == 1 else { return }
        guard let dish = visibleDishes.first(where: { $0.id == dishId }) else { return }
        startBuilder(RecipeDraftViewModel(dish: dish))
    }

    private func handleDetailMissing(dishId: String) {
        path.removeAll { $0 == .detail(dishId: dishId) }
    }

    private func handleCloseBuilder() {
        path.removeAll()
    }

    private func handleDeleteRequest(_ dish: Dish) {
        let window: Duration = .seconds(4)
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) {
            deletionCoordinator.scheduleDeletion(
                of: dish,
                repo: dishRepository,
                uid: uid,
                window: window
            )
        }
    }

    private func handleUndoDelete(_ pending: RecipeDeletionCoordinator.Pending) {
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) {
            deletionCoordinator.undo(dishId: pending.dishId)
        }
    }

    private func handleSave(draft: RecipeDraftViewModel) {
        Task {
            let didSave = await draftKeeper.save(draft, history: ingredientHistory)
            guard didSave else { return }
            let outcome = draft.photoSaveOutcome
            handleCloseBuilder()
            if let outcome {
                presentToast(Self.photoToast(outcome))
            }
        }
    }

    private static func photoToast(_ outcome: RecipeDraftViewModel.PhotoSaveOutcome) -> String {
        switch outcome {
        case .dropped: String(localized: "The photo didn't upload, so the recipe was saved without it.")
        case .keptPrevious: String(localized: "The new photo didn't upload, so the old one stays.")
        }
    }

    private func enterSelectionMode() {
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb)) {
            selectionMode = true
        }
    }

    private func exitSelectionMode() {
        resetSelection()
    }

    private func resetSelection() {
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb)) {
            selectionMode = false
            selectedDishIDs.removeAll()
        }
    }

    private func toggleSelection(_ dish: Dish) {
        guard let id = dish.id else { return }
        if selectedDishIDs.contains(id) {
            selectedDishIDs.remove(id)
        } else {
            guard selectedDishIDs.count < RecipeShareCodec.maxRecipes else {
                presentToast(String(localized: "You can share up to \(RecipeShareCodec.maxRecipes) recipes"))
                return
            }
            selectedDishIDs.insert(id)
        }
    }

    private func presentToast(_ message: String) {
        toastMessage = message
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard toastMessage == message else { return }
            toastMessage = nil
        }
    }

    private func handleShare(_ dish: Dish) {
        shareViewModel = RecipeShareViewModel(dishes: [dish])
    }

    private func handleShareFromDetail(dishId: String) {
        guard let dish = visibleDishes.first(where: { $0.id == dishId }) else { return }
        handleShare(dish)
    }

    private func handleSend() {
        let selected = visibleDishes.filter { dish in
            guard let id = dish.id else { return false }
            return selectedDishIDs.contains(id)
        }
        guard !selected.isEmpty else { return }
        shareViewModel = RecipeShareViewModel(dishes: selected)
    }

    private func handleShareCompleted() {
        shareViewModel = nil
        resetSelection()
    }
}

private struct EmptyStateCTAPressStyle: ButtonStyle {

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(AppColor.accentCta, in: Capsule())
            .pressTransform(
                isPressed: configuration.isPressed,
                restingOpacity: 1.0,
                pressedOpacity: 0.7,
                pressedScale: 0.98,
                duration: 0.14
            )
    }
}
