import CaloriestShared
import FirebaseFirestore
import OSLog
import SwiftUI

struct RecipeBuilderCover: View {

    let uid: String
    let seedName: String

    var body: some View {
        RecipeBuilderCoverBody(uid: uid, seedName: seedName)
    }
}

private struct RecipeBuilderCoverBody: View {

    private static let logger: Logger = .caloriest(.recipe)

    let uid: String
    let seedName: String

    @FirestoreQuery private var ingredientHistory: [Ingredient]

    @State private var path: [RecipeRoute] = []
    @State private var sessionFound: [Ingredient] = []
    @State private var ingredientFilterResetToken = 0
    @Environment(\.dismiss) private var dismiss

    private let ingredientRepository = RepositoryFactory.ingredientRepository()

    init(uid: String, seedName: String) {
        self.uid = uid
        self.seedName = seedName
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
            Color.clear
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: RecipeRoute.self) { route in
                    destination(for: route)
                }
        }
        .background(OnbBackground().ignoresSafeArea())
        .onAppear {
            Self.logger.info("[Recipe] RecipeBuilderCover.appear seedLength=\(seedName.count, privacy: .public)")
            guard path.isEmpty else { return }
            let draft = RecipeDraftViewModel()
            draft.name = seedName
            path = [.nameStep(draft)]
        }
        .onDisappear {
            Self.logger.info("[Recipe] RecipeBuilderCover.disappear")
        }
    }

    @ViewBuilder
    private func destination(for route: RecipeRoute) -> some View {
        switch route {
        case let .nameStep(draft):
            RecipeNameStepView(
                draft: draft,
                onClose: handleClose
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
                history: ingredientHistory,
                sessionFound: sessionFound,
                filterResetToken: ingredientFilterResetToken,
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
        Self.logger.info("[Recipe] RecipeBuilderCover.push \(String(describing: route), privacy: .public)")
        path.append(route)
    }

    private func pop() {
        guard !path.isEmpty else { return }
        path.removeLast()
    }

    private func handleClose() {
        Self.logger.info("[Recipe] RecipeBuilderCover.close")
        dismiss()
    }

    private func handleSelectionAdd(_ ingredients: [Ingredient], draft: RecipeDraftViewModel) {
        draft.appendIngredients(ingredients)
        sessionFound.removeAll()
        pop()
    }

    private func handleSelectionBack() {
        sessionFound.removeAll()
        pop()
    }

    private func handleIngredientPick(_ ingredient: Ingredient, draft: RecipeDraftViewModel) {
        Self.logger.info("[Recipe] RecipeBuilderCover.ingredientPick name=\(ingredient.name, privacy: .public)")
        if !sessionFound.contains(where: { $0.identity.matches(ingredient.identity) }) {
            sessionFound.insert(ingredient, at: 0)
        }
        unwindToSelection()
        ingredientFilterResetToken += 1
        guard ingredient.id == nil else { return }
        Task { @MainActor in
            guard let stored = try? await ingredientRepository.upsert(
                ingredient,
                matching: ingredientHistory,
                uid: uid
            ) else { return }
            adoptStoredIngredientID(stored, replacing: ingredient.identity)
        }
    }

    private func adoptStoredIngredientID(_ stored: Ingredient, replacing identity: IngredientIdentity) {
        guard stored.id?.trimmedNonEmpty != nil else { return }
        guard let index = sessionFound.firstIndex(where: { $0.id == nil && $0.identity.matches(identity) }) else { return }
        sessionFound[index] = stored
    }

    private func unwindToSelection() {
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
        Self.logger.info("[Recipe] RecipeBuilderCover.save")
        Task {
            let saved = await draft.save(uid: uid, history: ingredientHistory)
            if saved {
                dismiss()
            }
        }
    }
}
