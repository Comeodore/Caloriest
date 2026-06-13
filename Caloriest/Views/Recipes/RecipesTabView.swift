import CaloriestShared
import FirebaseFirestore
import OSLog
import SwiftUI

struct RecipesTabView: View {

    let uid: String

    var body: some View {
        RecipesTabBody(uid: uid)
    }
}

private struct RecipesTabBody: View {

    private static let logger: Logger = .caloriest(.recipe)

    let uid: String

    @FirestoreQuery private var dishes: [Dish]
    @FirestoreQuery private var ingredientHistory: [Ingredient]

    @State private var path: [RecipeRoute] = []
    @State private var deletionCoordinator = RecipeDeletionCoordinator()
    @State private var dishPendingDelete: Dish?
    @State private var uiTestDishes: [Dish] = []
    @State private var uiTestIngredients: [Ingredient] = []
    @State private var emptyStateAllowed: Bool = false

    private let dishRepository = RepositoryFactory.dishRepository()
    private let ingredientRepository = RepositoryFactory.ingredientRepository()

    init(uid: String) {
        self.uid = uid
        self._dishes = FirestoreQuery(
            collectionPath: "users/\(uid)/dishes",
            predicates: [.order(by: "name", descending: false)]
        )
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
        .task(id: emptyStateGraceKey) {
            guard !emptyStateAllowed, visibleDishes.isEmpty else { return }
            if RepositoryFactory.isUITestBypassActive {
                emptyStateAllowed = true
                return
            }
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled, visibleDishes.isEmpty else { return }
            Self.logger.info("[Recipe] RecipesTab.emptyStateGrace elapsed → empty state allowed")
            emptyStateAllowed = true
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

    private var emptyStateGraceKey: Bool {
        visibleDishes.isEmpty
    }

    private var rootContent: some View {
        ScrollView {
            if !visibleDishes.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    titleRow
                    listContent
                }
                .padding(.bottom, 4)
            } else if emptyStateAllowed {
                VStack(alignment: .leading, spacing: 0) {
                    titleRow
                    emptyState
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .containerRelativeFrame(.vertical, alignment: .top)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    titleRow
                    Spacer(minLength: 0)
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
        Text("Recipes")
            .font(AppFont.dateTitle)
            .kerning(0.36)
            .foregroundStyle(AppColor.textPrimary)
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 8)
    }

    private var listContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            NewRecipeCTA(onTap: handleNewRecipe)
                .padding(.top, 6)
            RecipeFieldLabel("Your recipes")
                .padding(.top, 14)
            GlassSurface(radius: Radius.recipeListCard, padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(visibleDishes.enumerated()), id: \.element.id) { index, dish in
                        RecipeRow(
                            dish: dish,
                            onOpen: { handleOpen(dish) },
                            onDelete: { handleDeleteRequest(dish) }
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
                .overlay(ChefPotIcon(size: 30, color: AppColor.accentWarn))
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
                PlusIcon(size: 18, color: .white)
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
            if let pending = deletionCoordinator.visibleToast {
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
                onBack: pop,
                onAdd: { handleSelectionAdd($0, draft: draft) },
                onFindNew: { push(.ingredientSearch(draft)) }
            )
        case let .ingredientSearch(draft):
            IngredientSearchView(
                uid: uid,
                draft: draft,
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
        pop()
    }

    private func handleIngredientPick(_ ingredient: Ingredient, draft: RecipeDraftViewModel) {
        let existingRow = draft.row(matching: ingredient.identity)
        Self.logger
            .info(
                "[Recipe] RecipesTab.ingredientPick name=\(ingredient.name, privacy: .public) duplicate=\(existingRow != nil, privacy: .public)"
            )
        if let existingRow {
            unwindToIngredientsStep()
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(450))
                draft.highlightRow(existingRow.rowId)
            }
            return
        }
        draft.appendIngredients([ingredient])
        unwindToIngredientsStep()
        let appendedRowId = draft.rows.last?.rowId
        Task { @MainActor in
            let stored = await upsertIntoHistory(ingredient)
            if let appendedRowId, let storedId = stored.id {
                draft.linkRow(appendedRowId, toIngredientId: storedId)
            }
        }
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

    private func unwindToIngredientsStep() {
        Self.logger.info("[Recipe] RecipesTab.unwind to ingredientsStep depth=\(path.count, privacy: .public)")
        path.removeAll(where: isPickFlowRoute)
    }

    private func isPickFlowRoute(_ route: RecipeRoute) -> Bool {
        switch route {
        case .ingredientSelect, .ingredientSearch, .scan:
            true
        case .nameStep, .ingredientsStep, .reviewStep:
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
