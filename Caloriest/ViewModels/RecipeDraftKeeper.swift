import Foundation
import Observation
import UIKit

@Observable
final nonisolated class RecipeDraftKeeper {

    private(set) var unfinished: RecipeDraftSnapshot?

    private let store: RecipeDraftStore
    private let dishRepository: DishRepositoryProtocol
    private let imageRepository: RecipeImageRepositoryProtocol

    init(
        store: RecipeDraftStore,
        dishRepository: DishRepositoryProtocol = RepositoryFactory.dishRepository(),
        imageRepository: RecipeImageRepositoryProtocol = RepositoryFactory.recipeImageRepository()
    ) {
        self.store = store
        self.dishRepository = dishRepository
        self.imageRepository = imageRepository
    }

    func reload() {
        let stored = store.load()
        guard unfinished != stored else { return }
        unfinished = stored
    }

    func keep(_ snapshot: RecipeDraftSnapshot?) {
        store.save(snapshot)
    }

    func keepPhoto(_ photo: Data?) {
        store.savePhoto(photo)
    }

    func close(_ draft: RecipeDraftViewModel) {
        store.save(draft.snapshot)
        reload()
    }

    func refresh() async {
        reload()
        guard let recipeId = unfinished?.original?.id else { return }
        guard await !dishRepository.canBeEdited(dishId: recipeId, uid: store.uid) else { return }
        discard()
    }

    func save(_ draft: RecipeDraftViewModel, history: [Ingredient]) async -> Bool {
        let saved = await draft.save(uid: store.uid, history: history)
        close(draft)
        return saved
    }

    func resume() -> RecipeDraftViewModel? {
        guard let snapshot = store.load() else { return nil }
        return RecipeDraftViewModel(
            snapshot: snapshot,
            unsentPhoto: store.loadPhoto().flatMap(UIImage.init(data:)),
            dishRepository: dishRepository,
            imageRepository: imageRepository
        )
    }

    @discardableResult
    func discard() -> Task<Void, Never>? {
        defer { reload() }
        guard let snapshot = store.load() else { return nil }
        let draft = RecipeDraftViewModel(
            snapshot: snapshot,
            dishRepository: dishRepository,
            imageRepository: imageRepository
        )
        draft.discard()
        store.clear()
        return draft.photoCleanupTask
    }
}
