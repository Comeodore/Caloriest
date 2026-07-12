import Foundation

@Observable
final nonisolated class LaunchPrefetcher {

    enum Source: String, CaseIterable {
        case user
        case privateProfile
        case diaryToday
        case dishes
        case recents
        case libraryFoods
    }

    typealias ReadinessStream = @Sendable (String, CalendarDay) -> AsyncStream<ReadinessSnapshot>

    private let streams: [Source: ReadinessStream]

    init(
        user: @escaping ReadinessStream = { uid, _ in ProfileRepository().observeUserReadiness(uid: uid) },
        privateProfile: @escaping ReadinessStream = { uid, _ in ProfileRepository().observePrivateProfileReadiness(uid: uid) },
        diaryToday: @escaping ReadinessStream = { uid, day in DiaryRepository().observeTodayReadiness(uid: uid, day: day) },
        dishes: @escaping ReadinessStream = { uid, _ in DishRepository().observeReadiness(uid: uid) },
        recents: @escaping ReadinessStream = { uid, _ in DiaryRepository().observeRecentsReadiness(uid: uid) },
        libraryFoods: @escaping ReadinessStream = { uid, _ in FoodRepository().observeLibraryReadiness(uid: uid) }
    ) {
        streams = [
            .user: user,
            .privateProfile: privateProfile,
            .diaryToday: diaryToday,
            .dishes: dishes,
            .recents: recents,
            .libraryFoods: libraryFoods
        ]
    }

    func prefetch(uid: String, day: CalendarDay) async {
        await withTaskGroup(of: Source.self) { group in
            for source in Source.allCases {
                guard let stream = streams[source] else { continue }
                group.addTask {
                    await Self.awaitReadiness(source: source, stream: stream(uid, day))
                }
            }
            var remaining = Set(Source.allCases)
            for await ready in group {
                remaining.remove(ready)
                if remaining.isEmpty {
                    group.cancelAll()
                    break
                }
            }
        }
    }

    private static func awaitReadiness(source: Source, stream: AsyncStream<ReadinessSnapshot>) async -> Source {
        for await snapshot in stream where snapshot.isReady {
            return source
        }
        return source
    }
}
