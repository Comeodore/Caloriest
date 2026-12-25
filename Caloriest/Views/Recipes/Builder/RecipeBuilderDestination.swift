import OSLog
import SwiftUI

struct RecipeBuilderDestination: View {

    private static let logger: Logger = .caloriest(.recipe)

    let route: RecipeRoute
    let uid: String
    let history: [Ingredient]
    let foods: [Food]
    @Binding var path: [RecipeRoute]
    @Binding var picks: IngredientPicks
    let onClose: () -> Void
    let onSave: (RecipeDraftViewModel) -> Void

    private let ingredientRepository = RepositoryFactory.ingredientRepository()

    var body: some View {
        screen
            .environment(\.sheetHeaderTopPadding, SheetHeader.fullScreenTopPadding)
    }

    @ViewBuilder
    private var screen: some View {
        switch route {
        case .detail:
            EmptyView()
        case let .nameStep(draft):
            RecipeNameStepView(
                draft: draft,
                onClose: onClose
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
                onSave(draft)
            }
        case let .ingredientSelect(draft):
            IngredientSelectionView(
                draft: draft,
                history: history,
                foods: foods,
                picks: $picks,
                onBack: handleSelectionBack,
                onAdd: { handleSelectionAdd($0, draft: draft) },
                onFindNew: { seed in push(.ingredientSearch(draft, seed: seed)) },
                onScan: { push(.scan(draft)) },
                onCreate: { name in push(.createProduct(draft, ProductPrefill(name: name.trimmedNonEmpty?.raisedInitial))) },
                onExisting: { handleExisting($0, draft: draft) }
            )
        case let .createProduct(draft, prefill):
            ProductFormView(
                prefill: prefill,
                uid: uid,
                onSaved: { handleCreated($0.cartItem, barcode: prefill.barcode, draft: draft) },
                onLeave: leaveProductForm,
                onClose: onClose
            )
        case let .ingredientSearch(draft, seed):
            IngredientSearchView(
                uid: uid,
                draft: draft,
                seed: seed,
                ownProducts: OwnProducts(foods: foods),
                onBack: pop,
                onCreateProduct: { push(.createProduct(draft, $0)) },
                onPick: { handleIngredientPick($0, draft: draft) }
            )
        case let .scan(draft):
            IngredientScanView(
                uid: uid,
                ownProducts: OwnProducts(foods: foods),
                onBack: pop,
                onSearchOnline: { handleScanSearchOnline(draft: draft) },
                onCreateProduct: { handleScanCreateProduct($0, draft: draft) },
                onPick: { handleIngredientPick($0, draft: draft) }
            )
        }
    }

    private func push(_ route: RecipeRoute) {
        path.append(route)
    }

    private func pop() {
        guard !path.isEmpty else { return }
        path.removeLast()
    }

    private func handleScanSearchOnline(draft: RecipeDraftViewModel) {
        path.removeAll(where: \.isScan)
        guard !path.contains(where: \.isIngredientSearch) else { return }
        push(.ingredientSearch(draft, seed: ""))
    }

    private func handleScanCreateProduct(_ prefill: ProductPrefill, draft: RecipeDraftViewModel) {
        guard path.contains(where: \.isScan) else { return }
        path.removeAll(where: \.isScan)
        push(.createProduct(draft, prefill))
    }

    private func handleSelectionAdd(_ ingredients: [Ingredient], draft: RecipeDraftViewModel) {
        draft.appendIngredients(ingredients)
        picks = IngredientPicks()
        pop()
    }

    private func handleSelectionBack() {
        picks = IngredientPicks()
        pop()
    }

    private func leaveProductForm() {
        path.removeAll(where: \.isCreateProduct)
    }

    private func handleCreated(_ item: CartItem, barcode: String?, draft: RecipeDraftViewModel) {
        guard case let .food(created) = item else { return }
        var ingredient = Ingredient(from: created)
        ingredient.barcode = barcode
        handleIngredientPick(ingredient, draft: draft)
    }

    private func handleExisting(_ row: RecipeDraftViewModel.Row, draft: RecipeDraftViewModel) {
        guard picks.hasTicked else {
            returnToRow(row, draft: draft)
            return
        }
        picks.alreadyAddedName = row.name
        path.removeAll(where: \.isAboveIngredientSelection)
    }

    private func returnToRow(_ row: RecipeDraftViewModel.Row, draft: RecipeDraftViewModel) {
        draft.pointToExistingRow(row)
        picks = IngredientPicks()
        path.removeAll(where: \.isAboveIngredients)
    }

    private func handleIngredientPick(_ ingredient: Ingredient, draft: RecipeDraftViewModel) {
        if let row = draft.row(matching: ingredient.identity) {
            handleExisting(row, draft: draft)
            return
        }
        picks.add(ingredient)
        path.removeAll(where: \.isAboveIngredientSelection)
        guard ingredient.id == nil else { return }
        Task { @MainActor in
            guard let stored = await storeInHistory(ingredient) else { return }
            picks.adopt(stored, replacing: ingredient.identity)
        }
    }

    private func storeInHistory(_ ingredient: Ingredient) async -> Ingredient? {
        do {
            return try await ingredientRepository.upsert(ingredient, matching: history, uid: uid)
        } catch {
            Self.logger
                .error(
                    "[Recipe] builder.historyUpsert failed name=\(ingredient.name, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                )
            return nil
        }
    }
}
