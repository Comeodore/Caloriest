import FirebaseFirestore
import SwiftUI

struct RecipeBuilderCover: View {

    let uid: String
    let seedName: String

    var body: some View {
        RecipeBuilderCoverBody(uid: uid, seedName: seedName)
    }
}

private struct RecipeBuilderCoverBody: View {

    let uid: String
    let seedName: String

    @FirestoreQuery private var ingredientHistory: [Ingredient]
    @FirestoreQuery private var foods: [Food]

    @State private var path: [RecipeRoute] = []
    @State private var picks = IngredientPicks()
    @State private var draftKeeper: RecipeDraftKeeper
    @State private var waitingDraft: RecipeDraftViewModel?
    @Environment(\.dismiss) private var dismiss

    init(uid: String, seedName: String) {
        self.uid = uid
        self.seedName = seedName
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
                dismiss()
            }
        }
    }
}
