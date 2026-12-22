@preconcurrency import FirebaseFirestore
import Foundation

nonisolated struct LaunchPrefetcher {

    let db: Firestore

    init(db: Firestore = Firestore.firestore()) {
        self.db = db
    }

    func prefetch(uid: String, day: CalendarDay) async {
        let diary = DiaryRepository(db: db)
        async let profile: Void = load(FirestorePaths.privateProfile(db, uid).parent, as: PrivateProfile.self)
        async let dishes: Void = load(DishRepository(db: db).dishesQuery(uid: uid), as: Dish.self)
        async let foods: Void = load(FoodRepository(db: db).ownLibraryQuery(uid: uid), as: Food.self)
        async let today: Void = load(diary.entriesQuery(uid: uid, day: day), as: DiaryEntry.self)
        async let recents: Void = load(diary.recentsQuery(uid: uid), as: DiaryEntry.self)
        _ = await (profile, dishes, foods, today, recents)
    }

    private func load<T: Decodable>(_ query: Query, as type: T.Type) async {
        guard case let .success(snapshot) = await query.firstAnswer() else { return }
        Task.detached(priority: .background) {
            snapshot.documents.logUnreadable(as: type)
        }
    }
}
