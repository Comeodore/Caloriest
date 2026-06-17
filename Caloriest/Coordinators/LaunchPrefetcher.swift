import CaloriestShared
import Foundation
import OSLog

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

    private static let logger: Logger = .caloriest(.appLifecycle)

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
        Self.logger
            .info(
                "[App] LaunchPrefetcher.start uid=\(uid, privacy: .private) day=\(day.iso, privacy: .public) sources=\(Source.allCases.count, privacy: .public)"
            )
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
                Self.logger
                    .info(
                        "[App] LaunchPrefetcher.sourceReady source=\(ready.rawValue, privacy: .public) remaining=\(remaining.count, privacy: .public)"
                    )
                if remaining.isEmpty {
                    Self.logger.info("[App] LaunchPrefetcher.allReady — essential payload warm for all tabs")
                    group.cancelAll()
                    break
                }
            }
        }
        Self.logger.info("[App] LaunchPrefetcher.detach uid=\(uid, privacy: .private) — readiness listeners released")
    }

    private static func awaitReadiness(source: Source, stream: AsyncStream<ReadinessSnapshot>) async -> Source {
        for await snapshot in stream {
            if snapshot.isReady {
                logger
                    .info(
                        "[App] LaunchPrefetcher.readinessMet source=\(source.rawValue, privacy: .public) origin=\(snapshot.isFromCache ? "cached-with-content" : "server", privacy: .public)"
                    )
                return source
            }
            logger
                .debug(
                    "[App] LaunchPrefetcher.readinessPending source=\(source.rawValue, privacy: .public) (empty cached snapshot — waiting for server)"
                )
        }
        logger.info("[App] LaunchPrefetcher.streamEnded source=\(source.rawValue, privacy: .public) — treated ready")
        return source
    }
}
