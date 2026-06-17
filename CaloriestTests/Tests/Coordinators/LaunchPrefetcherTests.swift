import CaloriestShared
import os
import XCTest
@testable import Caloriest

@MainActor
final class LaunchPrefetcherTests: BaseTestCase {

    private let testDay = CalendarDay(year: 2026, month: 6, day: 17)
    private let testUID = "uid-prefetch-test"

    private func warmStream() -> @Sendable (String, CalendarDay) -> AsyncStream<ReadinessSnapshot> {
        { _, _ in
            AsyncStream { continuation in
                continuation.yield(ReadinessSnapshot(isFromCache: true, isEmpty: false))
                continuation.finish()
            }
        }
    }

    private func coldThenServerStream() -> @Sendable (String, CalendarDay) -> AsyncStream<ReadinessSnapshot> {
        { _, _ in
            AsyncStream { continuation in
                continuation.yield(ReadinessSnapshot(isFromCache: true, isEmpty: true))
                continuation.yield(ReadinessSnapshot(isFromCache: false, isEmpty: false))
                continuation.finish()
            }
        }
    }

    private func finishingWithoutReadyStream() -> @Sendable (String, CalendarDay) -> AsyncStream<ReadinessSnapshot> {
        { _, _ in
            AsyncStream { continuation in
                continuation.finish()
            }
        }
    }

    func test_prefetch_allWarmSources_completesImmediatelyWithoutServerSnapshot() async {
        let warm = warmStream()
        let prefetcher = LaunchPrefetcher(
            user: warm,
            privateProfile: warm,
            diaryToday: warm,
            dishes: warm,
            recents: warm,
            libraryFoods: warm
        )

        await prefetcher.prefetch(uid: testUID, day: testDay)
    }

    func test_prefetch_coldCacheSource_waitsForServerSnapshot_beforeCompleting() async {
        let warm = warmStream()
        let coldThenServer = coldThenServerStream()
        let prefetcher = LaunchPrefetcher(
            user: warm,
            privateProfile: warm,
            diaryToday: coldThenServer,
            dishes: warm,
            recents: warm,
            libraryFoods: warm
        )

        await prefetcher.prefetch(uid: testUID, day: testDay)
    }

    func test_prefetch_andCombine_doesNotCompleteUntilLastSourceBecomesReady() async {
        let gateIsBlockingLock = OSAllocatedUnfairLock<CheckedContinuation<Void, Never>?>(initialState: nil)
        let gateOpenLock = OSAllocatedUnfairLock<CheckedContinuation<Void, Never>?>(initialState: nil)
        let prefetchCompleted = OSAllocatedUnfairLock<Bool>(initialState: false)

        let instant = warmStream()
        let gatedLibraryFoods: @Sendable (String, CalendarDay) -> AsyncStream<ReadinessSnapshot> = { _, _ in
            AsyncStream { continuation in
                Task {
                    await withCheckedContinuation { (openWait: CheckedContinuation<Void, Never>) in
                        gateOpenLock.withLock { $0 = openWait }
                        gateIsBlockingLock.withLock { $0 }?.resume()
                    }
                    continuation.yield(ReadinessSnapshot(isFromCache: false, isEmpty: false))
                    continuation.finish()
                }
            }
        }

        let prefetcher = LaunchPrefetcher(
            user: instant,
            privateProfile: instant,
            diaryToday: instant,
            dishes: instant,
            recents: instant,
            libraryFoods: gatedLibraryFoods
        )

        let prefetchTask = Task {
            await prefetcher.prefetch(uid: testUID, day: testDay)
            prefetchCompleted.withLock { $0 = true }
        }

        await withCheckedContinuation { (blockSignal: CheckedContinuation<Void, Never>) in
            gateIsBlockingLock.withLock { $0 = blockSignal }
        }

        XCTAssertFalse(
            prefetchCompleted.withLock { $0 },
            "AND-combine: prefetch must NOT return while libraryFoods gate is still closed. " +
                "If prefetch short-circuited before all sources were ready, prefetchCompleted would be true here. " +
                "Spec source: withTaskGroup remaining-set contract — all six Source cases must yield ready before break."
        )

        gateOpenLock.withLock { $0 }?.resume()
        await prefetchTask.value

        XCTAssertTrue(
            prefetchCompleted.withLock { $0 },
            "AND-combine: prefetch MUST return after the last gated source (libraryFoods) yields ready. " +
                "Spec source: LaunchPrefetcher.prefetch remaining.isEmpty → group.cancelAll() + break."
        )
    }

    func test_prefetch_streamThatEndsWithoutReadySnapshot_isTreatedAsReady() async {
        let warm = warmStream()
        let endingWithoutReady = finishingWithoutReadyStream()

        let prefetcher = LaunchPrefetcher(
            user: warm,
            privateProfile: warm,
            diaryToday: endingWithoutReady,
            dishes: warm,
            recents: warm,
            libraryFoods: warm
        )

        await prefetcher.prefetch(uid: testUID, day: testDay)
    }

    func test_prefetch_multipleSourcesAreAndCombined_remainingCountReachesZero() async {
        let gateIsBlockingLock = OSAllocatedUnfairLock<CheckedContinuation<Void, Never>?>(initialState: nil)
        let gateOpenLock = OSAllocatedUnfairLock<CheckedContinuation<Void, Never>?>(initialState: nil)
        let prefetchCompleted = OSAllocatedUnfairLock<Bool>(initialState: false)

        let instant = warmStream()
        let gatedPrivateProfile: @Sendable (String, CalendarDay) -> AsyncStream<ReadinessSnapshot> = { _, _ in
            AsyncStream { continuation in
                Task {
                    await withCheckedContinuation { (openWait: CheckedContinuation<Void, Never>) in
                        gateOpenLock.withLock { $0 = openWait }
                        gateIsBlockingLock.withLock { $0 }?.resume()
                    }
                    continuation.yield(ReadinessSnapshot(isFromCache: false, isEmpty: false))
                    continuation.finish()
                }
            }
        }

        let prefetcher = LaunchPrefetcher(
            user: instant,
            privateProfile: gatedPrivateProfile,
            diaryToday: instant,
            dishes: instant,
            recents: instant,
            libraryFoods: instant
        )

        let prefetchTask = Task {
            await prefetcher.prefetch(uid: testUID, day: testDay)
            prefetchCompleted.withLock { $0 = true }
        }

        await withCheckedContinuation { (blockSignal: CheckedContinuation<Void, Never>) in
            gateIsBlockingLock.withLock { $0 = blockSignal }
        }

        XCTAssertFalse(
            prefetchCompleted.withLock { $0 },
            "AND-combine: prefetch must NOT return while privateProfile gate is still closed. " +
                "A buggy combine that short-circuits when remaining drops to zero prematurely (e.g. starting at 5 " +
                "instead of 6) would complete here and make this assertion fail. " +
                "Spec source: Source.allCases has exactly 6 members — all must be collected before remaining.isEmpty."
        )

        gateOpenLock.withLock { $0 }?.resume()
        await prefetchTask.value

        XCTAssertTrue(
            prefetchCompleted.withLock { $0 },
            "AND-combine: prefetch MUST return after the last gated source (privateProfile) yields ready. " +
                "Spec source: LaunchPrefetcher.prefetch remaining.isEmpty → group.cancelAll() + break."
        )
    }
}
