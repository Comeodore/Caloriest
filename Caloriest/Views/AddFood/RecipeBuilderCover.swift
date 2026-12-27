import SwiftUI

struct RecipeBuilderCover: View {

    let uid: String
    let seedName: String
    let onSaved: (RecipeDraftViewModel.PhotoSaveOutcome?) -> Void

    var body: some View {
        RecipeBuilderCoverBody(uid: uid, seedName: seedName, onSaved: onSaved)
    }
}

private struct RecipeBuilderCoverBody: View {

    let uid: String
    let seedName: String
    let onSaved: (RecipeDraftViewModel.PhotoSaveOutcome?) -> Void

    @Stored(.recentIngredients) private var ingredientHistory: [Ingredient]
    @Stored(.libraryFoods) private var foods: [Food]

    @State private var path: [RecipeRoute] = []
    @State private var picks = IngredientPicks()
    @State private var draftKeeper: RecipeDraftKeeper
    @State private var waitingDraft: RecipeDraftViewModel?
    @Environment(\.dismiss) private var dismiss

    init(uid: String, seedName: String, onSaved: @escaping (RecipeDraftViewModel.PhotoSaveOutcome?) -> Void) {
        self.uid = uid
        self.seedName = seedName
        self.onSaved = onSaved
        self._draftKeeper = State(initialValue: RecipeDraftKeeper(store: RecipeDraftStore(uid: uid)))
    }

    var body: some View {
        NavigationStack(path: $path) {
            Color.clear
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: RecipeRoute.self) { route in
                    RecipeBuilderDestination(
                        route: route,
                        uid: uid,
                        history: ingredientHistory,
                        foods: foods,
                        path: $path,
                        picks: $picks,
                        onClose: handleClose,
                        onSave: handleSave
                    )
                }
        }
        .background(OnbBackground().ignoresSafeArea())
        .keepsRecipeDraft(path.lazy.compactMap(\.startedDraft).first, in: draftKeeper)
        .unfinishedRecipeAlert(
            keeper: draftKeeper,
            waiting: $waitingDraft,
            onOpen: openBuilder,
            onCancel: handleClose
        )
        .onAppear(perform: start)
    }

    private func start() {
        guard path.isEmpty else { return }
        let draft = RecipeDraftViewModel(suggestedName: seedName)
        draftKeeper.reload()
        guard draftKeeper.unfinished == nil else {
            waitingDraft = draft
            return
        }
        openBuilder(draft)
    }

    private func openBuilder(_ draft: RecipeDraftViewModel) {
        path = [.nameStep(draft)]
    }

    private func handleClose() {
        dismiss()
    }

    private func handleSave(draft: RecipeDraftViewModel) {
        Task {
            let saved = await draftKeeper.save(draft, history: ingredientHistory)
            if saved {
                onSaved(draft.photoSaveOutcome)
                dismiss()
            }
        }
    }
}
