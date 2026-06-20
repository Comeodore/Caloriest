import CaloriestShared
import FirebaseFirestore
import OSLog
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

    private static let logger: Logger = .caloriest(.appLifecycle)

    let dishes: [Dish]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .center, spacing: 12) {
                        Text("Recipes")
                            .font(AppFont.dateTitle)
                            .kerning(0.36)
                            .foregroundStyle(AppColor.textPrimary)
                            .lineLimit(1)
                        Spacer(minLength: 12)
                        ZStack {
                            Circle()
                                .fill(AppColor.bgTint)
                                .frame(width: 38, height: 38)
                            Image(systemName: "plus")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(AppColor.textPrimary)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 8)
                    RecipeFieldLabel("Your recipes")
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
            .background(OnbBackground().ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
        }
        .onAppear { Self.logger.info("[App] RecipesTab.prewarm mount — warming render pipeline behind launch ring") }
        .onDisappear { Self.logger.info("[App] RecipesTab.prewarm unmount — pipeline warmed, dropping layer") }
    }
}

private struct RecipesTabBody: View {

    private static let logger: Logger = .caloriest(.recipe)

    let uid: String
    let dishes: [Dish]

    @FirestoreQuery private var ingredientHistory: [Ingredient]

    @State private var path: [RecipeRoute] = []
    @State private var deletionCoordinator = RecipeDeletionCoordinator()
    @State private var dishPendingDelete: Dish?
    @State private var uiTestDishes: [Dish] = []
    @State private var uiTestIngredients: [Ingredient] = []
    @State private var sessionFound: [Ingredient] = []
    @State private var selectionMode: Bool = false
    @State private var selectedDishIDs: Set<String> = []
    @State private var shareViewModel: RecipeShareViewModel?
    @State private var pendingSelectionReset: Bool = false
    @State private var showsCapToast: Bool = false

    private let dishRepository = RepositoryFactory.dishRepository()
    private let ingredientRepository = RepositoryFactory.ingredientRepository()

    init(uid: String, dishes: [Dish]) {
        self.uid = uid
        self.dishes = dishes
        self._ingredientHistory = FirestoreQuery(
            collectionPath: "users/\(uid)/ingredients",
            predicates: [
                .order(by: "lastUsedAt", descending: true),
                .limit(to: 50)
            ]
        )
    }

    var body: some View {
        NavigationStack(path: $path) {
            rootContent
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: RecipeRoute.self) { route in
                    destination(for: route)
                }
        }
        .toolbar(path.isEmpty ? .visible : .hidden, for: .tabBar)
        .task {
            guard RepositoryFactory.isUITestBypassActive else { return }
            UITestDishStore.shared.seedFixtureIfNeeded()
            UITestIngredientStore.shared.seedFixtureIfNeeded()
            for await snapshot in UITestDishStore.shared.stream() {
                uiTestDishes = snapshot
            }
        }
        .task {
            guard RepositoryFactory.isUITestBypassActive else { return }
            for await snapshot in UITestIngredientStore.shared.stream() {
                uiTestIngredients = snapshot
            }
        }
        .onAppear {
            Self.logger
                .info(
                    "[Recipe] RecipesTab.appear uid=\(uid, privacy: .private) dishes=\(effectiveDishes.count, privacy: .public)"
                )
        }
        .onDisappear {
            Self.logger.info("[Recipe] RecipesTab.disappear")
        }
    }

    private var effectiveDishes: [Dish] {
        RepositoryFactory.isUITestBypassActive ? uiTestDishes : dishes
    }

    private var effectiveHistory: [Ingredient] {
        RepositoryFactory.isUITestBypassActive ? uiTestIngredients : ingredientHistory
    }

    private var visibleDishes: [Dish] {
        effectiveDishes.filter { dish in
            guard let id = dish.id else { return true }
            return deletionCoordinator.pending[id] == nil
        }
    }

    private var rootContent: some View {
        ScrollView {
            if !visibleDishes.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    titleRow
                    listContent
                }
                .padding(.bottom, 4)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    titleRow
                    emptyState
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .containerRelativeFrame(.vertical, alignment: .top)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .background(OnbBackground().ignoresSafeArea())
        .accessibilityIdentifier(AccessibilityID.Recipes.view)
        .overlay(alignment: .bottom) {
            undoToastOverlay
                .padding(.bottom, 12)
        }
        .overlay(alignment: .bottom) {
            sendBarOverlay
                .padding(.bottom, 16)
        }
        .overlay(alignment: .top) {
            capToastOverlay
                .padding(.top, 8)
        }
        .sheet(item: $shareViewModel, onDismiss: handleShareSheetDismissed) { viewModel in
            RecipeShareOptionsSheet(viewModel: viewModel, uid: uid) {
                handleShareCompleted()
            }
        }
        .alert(
            "Delete recipe?",
            isPresented: deleteAlertPresented,
            presenting: dishPendingDelete
        ) { dish in
            Button("Cancel", role: .cancel) {
                Self.logger.info("[Recipe] RecipesTab.deleteAlert cancel")
            }
            Button("Delete", role: .destructive) {
                handleConfirmDelete(dish)
            }
        } message: { _ in
            Text("Past diary entries are kept.")
        }
    }

    private var titleRow: some View {
        HStack(alignment: .center, spacing: 12) {
            Text("Recipes")
                .font(AppFont.dateTitle)
                .kerning(0.36)
                .foregroundStyle(AppColor.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 12)
            trailingControls
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    private var trailingControls: some View {
        ZStack(alignment: .trailing) {
            if selectionMode {
                cancelControl
                    .transition(.opacity.combined(with: .scale(scale: 0.85)))
            } else {
                HStack(alignment: .center, spacing: 10) {
                    if !visibleDishes.isEmpty {
                        shareControl
                    }
                    newRecipeControl
                }
                .transition(.opacity.combined(with: .scale(scale: 0.85)))
            }
        }
        .frame(height: 38, alignment: .trailing)
    }

    private var shareControl: some View {
        Button(action: enterSelectionMode) {
            headerCircle {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(AppColor.textPrimary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Share recipes")
        .accessibilityIdentifier("recipes.share.button")
    }

    private var newRecipeControl: some View {
        Button(action: handleNewRecipe) {
            headerCircle {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(AppColor.textPrimary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("New recipe")
        .accessibilityIdentifier(AccessibilityID.Recipes.newRecipeCTA)
    }

    private var cancelControl: some View {
        Button(action: exitSelectionMode) {
            Text("Cancel")
                .font(AppFont.headline)
                .foregroundStyle(AppColor.accentSystem)
                .padding(.trailing, 11)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Done sharing")
        .accessibilityIdentifier("recipes.share.doneButton")
    }

    private func headerCircle(@ViewBuilder _ glyph: () -> some View) -> some View {
        ZStack {
            Circle()
                .fill(AppColor.bgTint)
                .frame(width: 38, height: 38)
            glyph()
        }
    }

    private var listContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            RecipeFieldLabel(selectionMode ? "Select to share" : "Your recipes")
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
                            onToggleSelect: { toggleSelection(dish) },
                            selectionMode: selectionMode,
                            selected: isSelected(dish)
                        )
                        .hairlineBelow(index < visibleDishes.count - 1)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier(AccessibilityID.Recipes.rowID(at: index))
                    }
                }
                .animation(
                    AppMotion.ease(duration: AppMotion.Duration.rowCollapse),
                    value: visibleDishes.map(\.id)
                )
                .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: selectionMode)
                .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: selectedDishIDs)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(AccessibilityID.Recipes.listCard)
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
                .frame(maxWidth: 240)
            emptyStateCTA
                .padding(.top, 20)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 32)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Recipes.emptyState)
    }

    private var emptyStateCTA: some View {
        Button(action: handleNewRecipe) {
            HStack(spacing: 6) {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(.white)
                Text("New recipe")
                    .font(AppFont.headline)
                    .kerning(-0.43)
            }
            .foregroundStyle(.white)
            .frame(height: 44)
            .padding(.horizontal, 20)
        }
        .buttonStyle(EmptyStateCTAPressStyle())
        .accessibilityLabel("New recipe")
        .accessibilityIdentifier(AccessibilityID.Recipes.emptyNewRecipeButton)
    }

    private var undoToastOverlay: some View {
        ZStack {
            if !selectionMode, let pending = deletionCoordinator.visibleToast {
                UndoToastPlate(
                    message: "Deleted «\(pending.dishName)»",
                    undoIdentifier: AccessibilityID.Recipes.undoButton
                ) {
                    handleUndoDelete(pending)
                }
                .id(pending.id)
                .transition(
                    .offset(y: 20)
                        .combined(with: .scale(scale: 0.97))
                        .combined(with: .opacity)
                )
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(AccessibilityID.Recipes.undoToast)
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

    private var capToastOverlay: some View {
        ZStack {
            if showsCapToast {
                Text("You can share up to \(RecipeShareCodec.maxRecipes) recipes")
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
                    .accessibilityIdentifier("recipes.share.capToast")
            }
        }
        .frame(maxWidth: .infinity)
        .animation(AppMotion.standard(duration: AppMotion.Duration.toastIn), value: showsCapToast)
    }

    private func isSelected(_ dish: Dish) -> Bool {
        guard let id = dish.id else { return false }
        return selectedDishIDs.contains(id)
    }

    private var deleteAlertPresented: Binding<Bool> {
        Binding(
            get: { dishPendingDelete != nil },
            set: { isPresented in
                if !isPresented { dishPendingDelete = nil }
            }
        )
    }

    @ViewBuilder
    private func destination(for route: RecipeRoute) -> some View {
        switch route {
        case let .nameStep(draft):
            RecipeNameStepView(
                draft: draft,
                onClose: handleCloseBuilder
            ) {
                push(.ingredientsStep(draft))
            }
        case let .ingredientsStep(draft):
            RecipeIngredientsStepView(
                draft: draft,
                onBack: pop,
                onNext: { push(.reviewStep(draft)) },
                onAddIngredient: { push(.ingredientSelect(draft)) }
            )
        case let .reviewStep(draft):
            RecipeReviewStepView(
                draft: draft,
                onBack: pop
            ) {
                handleSave(draft: draft)
            }
        case let .ingredientSelect(draft):
            IngredientSelectionView(
                draft: draft,
                history: effectiveHistory,
                sessionFound: sessionFound,
                onBack: handleSelectionBack,
                onAdd: { handleSelectionAdd($0, draft: draft) },
                onFindNew: { seed in push(.ingredientSearch(draft, seed: seed)) },
                onScan: { push(.scan(draft)) }
            )
        case let .ingredientSearch(draft, seed):
            IngredientSearchView(
                uid: uid,
                draft: draft,
                seed: seed,
                onBack: pop,
                onScan: { push(.scan(draft)) },
                onPick: { handleIngredientPick($0, draft: draft) }
            )
        case let .scan(draft):
            IngredientScanView(
                uid: uid,
                onBack: pop
            ) {
                handleIngredientPick($0, draft: draft)
            }
        }
    }

    private func push(_ route: RecipeRoute) {
        Self.logger.info("[Recipe] RecipesTab.push \(String(describing: route), privacy: .public)")
        path.append(route)
    }

    private func pop() {
        Self.logger.info("[Recipe] RecipesTab.pop from \(String(describing: path.last), privacy: .public)")
        guard !path.isEmpty else { return }
        path.removeLast()
    }

    private func handleNewRecipe() {
        guard path.isEmpty else { return }
        Self.logger.info("[Recipe] RecipesTab.newRecipe tap")
        push(.nameStep(RecipeDraftViewModel()))
    }

    private func handleOpen(_ dish: Dish) {
        guard path.isEmpty else { return }
        Self.logger.info("[Recipe] RecipesTab.openRecipe dishId=\(dish.id ?? "—", privacy: .private)")
        push(.nameStep(RecipeDraftViewModel(dish: dish)))
    }

    private func handleCloseBuilder() {
        Self.logger.info("[Recipe] RecipesTab.closeBuilder")
        path.removeAll()
    }

    private func handleDeleteRequest(_ dish: Dish) {
        Self.logger.info("[Recipe] RecipesTab.deleteRequest dishId=\(dish.id ?? "—", privacy: .private)")
        dishPendingDelete = dish
    }

    private func handleConfirmDelete(_ dish: Dish) {
        Self.logger.info("[Recipe] RecipesTab.deleteConfirm dishId=\(dish.id ?? "—", privacy: .private)")
        let window: Duration = UITestEnvironment.isRunningUITests ? UITestEnvironment.undoWindowMs : .seconds(4)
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
        Self.logger.info("[Recipe] RecipesTab.undoDelete dishId=\(pending.dishId, privacy: .private)")
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) {
            deletionCoordinator.undo(dishId: pending.dishId)
        }
    }

    private func handleSelectionAdd(_ ingredients: [Ingredient], draft: RecipeDraftViewModel) {
        Self.logger.info("[Recipe] RecipesTab.selectionAdd count=\(ingredients.count, privacy: .public)")
        draft.appendIngredients(ingredients)
        sessionFound.removeAll()
        pop()
    }

    private func handleSelectionBack() {
        sessionFound.removeAll()
        pop()
    }

    private func handleIngredientPick(_ ingredient: Ingredient, draft: RecipeDraftViewModel) {
        let alreadyFound = sessionFound.contains { $0.identity.matches(ingredient.identity) }
        Self.logger
            .info(
                "[Recipe] RecipesTab.ingredientPick name=\(ingredient.name, privacy: .public) alreadyFound=\(alreadyFound, privacy: .public)"
            )
        if !alreadyFound {
            sessionFound.insert(ingredient, at: 0)
        }
        unwindToSelection()
        guard ingredient.id == nil else { return }
        Task { @MainActor in
            let stored = await upsertIntoHistory(ingredient)
            adoptStoredIngredientID(stored, replacing: ingredient.identity)
        }
    }

    private func adoptStoredIngredientID(_ stored: Ingredient, replacing identity: IngredientIdentity) {
        guard stored.id?.trimmedNonEmpty != nil else { return }
        guard let index = sessionFound.firstIndex(where: { $0.id == nil && $0.identity.matches(identity) }) else { return }
        sessionFound[index] = stored
        Self.logger
            .info(
                "[Recipe] RecipesTab.ingredientPick adopted stored id ingredientId=\(stored.id ?? "—", privacy: .private)"
            )
    }

    private func upsertIntoHistory(_ ingredient: Ingredient) async -> Ingredient {
        do {
            return try await ingredientRepository.upsert(ingredient, matching: effectiveHistory, uid: uid)
        } catch {
            Self.logger
                .error(
                    "[Recipe] RecipesTab.historyUpsert failed name=\(ingredient.name, privacy: .public) msg=\(error.localizedDescription, privacy: .public)"
                )
            return ingredient
        }
    }

    private func unwindToSelection() {
        Self.logger.info("[Recipe] RecipesTab.unwind to ingredientSelect depth=\(path.count, privacy: .public)")
        path.removeAll(where: isAboveSelectionRoute)
    }

    private func isAboveSelectionRoute(_ route: RecipeRoute) -> Bool {
        switch route {
        case .ingredientSearch, .scan:
            true
        case .ingredientSelect, .nameStep, .ingredientsStep, .reviewStep:
            false
        }
    }

    private func handleSave(draft: RecipeDraftViewModel) {
        Self.logger.info("[Recipe] RecipesTab.save tap")
        Task {
            let didSave = await draft.save(uid: uid, history: effectiveHistory)
            if didSave {
                handleCloseBuilder()
            }
        }
    }

    private func enterSelectionMode() {
        Self.logger.info("[Sharing] RecipesTab.selectionMode enter")
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb)) {
            selectionMode = true
        }
    }

    private func exitSelectionMode() {
        Self.logger
            .info("[Sharing] RecipesTab.selectionMode exit selected=\(selectedDishIDs.count, privacy: .public)")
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
                Self.logger
                    .info("[Sharing] RecipesTab.selectionCap hit at \(RecipeShareCodec.maxRecipes, privacy: .public)")
                presentCapToast()
                return
            }
            selectedDishIDs.insert(id)
        }
        Self.logger.info("[Sharing] RecipesTab.selectionCount=\(selectedDishIDs.count, privacy: .public)")
    }

    private func presentCapToast() {
        showsCapToast = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            showsCapToast = false
        }
    }

    private func handleSend() {
        let selected = visibleDishes.filter { dish in
            guard let id = dish.id else { return false }
            return selectedDishIDs.contains(id)
        }
        guard !selected.isEmpty else { return }
        Self.logger.info("[Sharing] RecipesTab.send tap recipes=\(selected.count, privacy: .public)")
        shareViewModel = RecipeShareViewModel(dishes: selected)
    }

    private func handleShareCompleted() {
        Self.logger.info("[Sharing] RecipesTab.shareCompleted — dismissing sheet, reset deferred until dismissal")
        pendingSelectionReset = true
        shareViewModel = nil
    }

    private func handleShareSheetDismissed() {
        guard pendingSelectionReset else { return }
        pendingSelectionReset = false
        Self.logger.info("[Sharing] RecipesTab.shareSheetDismissed — running deferred selection reset")
        resetSelection()
    }
}

private struct EmptyStateCTAPressStyle: ButtonStyle {

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(AppColor.accentSystem, in: Capsule())
            .pressTransform(
                isPressed: configuration.isPressed,
                restingOpacity: 1.0,
                pressedOpacity: 0.7,
                pressedScale: 0.98,
                duration: 0.14
            )
    }
}
