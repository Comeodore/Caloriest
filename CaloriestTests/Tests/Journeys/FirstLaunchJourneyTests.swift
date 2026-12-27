import CaloriestStore
import os
import XCTest
@testable import Caloriest

@MainActor
final class FirstLaunchJourneyTests: JourneyTestCase {

    private static let nameKey = "signedInName"
    private static let mostReadsAtOnce = 5

    private var nameBefore: Any?
    private var watching: [Task<Void, Never>] = []

    override func setUp() {
        super.setUp()
        nameBefore = UserDefaults.standard.object(forKey: Self.nameKey)
    }

    override func tearDown() {
        watching.forEach { $0.cancel() }
        watching = []
        UserDefaults.standard.set(nameBefore, forKey: Self.nameKey)
        super.tearDown()
    }

    private func watch(_ work: @escaping @MainActor () async -> Void) {
        watching.append(Task { await work() })
    }

    private func signInThroughWelcome() async throws -> LocalData {
        let data = try await makeData(started: false)
        let coordinator = AuthCoordinator(session: AccountSession(data: data)) { .ofAnna }
        XCTAssertEqual(coordinator.state, .signedOut)
        try await coordinator.signIn()
        SyncScheduler.shared.stop()
        XCTAssertEqual(coordinator.state, .signedIn(uid: server.uid))
        return data
    }

    private func openGate(of data: LocalData) -> (gate: ProfileGateViewModel, answers: OSAllocatedUnfairLock<[ProfileAnswer]>) {
        let answers = OSAllocatedUnfairLock<[ProfileAnswer]>(initialState: [])
        let gate = ProfileGateViewModel(observe: {
            AsyncStream { continuation in
                let reading = Task {
                    for await answer in ProfileRepository(data: data).observeProfile() {
                        answers.withLock { $0.append(answer) }
                        continuation.yield(answer)
                    }
                }
                continuation.onTermination = { _ in reading.cancel() }
            }
        })
        watch { await gate.start() }
        return (gate, answers)
    }

    func test_returningUserOnANewPhone_seesYesterdaysFood_andNeverTheOnboarding() async throws {
        let oldPhone = try await signedInPhone()
        try await onboardAMan(on: today.adding(days: -7), in: oldPhone.data)
        let soup = try await ownProduct("Soup", per100g: CachedMacros(kcal: 60, p: 3, f: 2, c: 7), in: oldPhone.data)
        try await add([(cartItem(soup), "350")], to: .lunch, on: yesterday, in: oldPhone.data)
        await oldPhone.sync.send()
        await waitUntilNothingWaits(on: oldPhone.data)
        oldPhone.sync.stop()
        oldPhone.data.vault.clear()

        let newPhone = try await signInThroughWelcome()
        let (gate, answers) = openGate(of: newPhone)
        await pollUntil(timeout: 5) { !answers.withLock { $0.isEmpty } }
        XCTAssertEqual(gate.stage, .looking, "Before the copy has arrived nobody is taken for a new user.")
        _ = await startSync(of: newPhone)

        await pollUntil(timeout: 5) { gate.stage == .diary }
        XCTAssertFalse(answers.withLock { $0.contains(.missing) }, "The onboarding never showed.")
        let page = CaloriesDayViewModel(observe: { _, day in DiaryRepository(data: newPhone).observeEntries(day: day) })
        watch { await page.start(uid: self.uid, day: self.yesterday) }
        await pollUntil(timeout: 5) { page.loadedDay == self.yesterday }
        XCTAssertEqual(page.entries.map(\.name), ["Soup"])
        let remaining = try await remainingKcal(on: yesterday, in: newPhone)
        XCTAssertEqual(remaining, 2140, "2350 less 210.")
    }

    func test_dayWithFood_isNeverShownEmpty_whileTheStoreIsBusy() async throws {
        let data = try await makeData()
        let soup = try await ownProduct("Soup", per100g: CachedMacros(kcal: 60, p: 3, f: 2, c: 7), in: data)
        try await add([(cartItem(soup), "350")], to: .lunch, on: today, in: data)
        let release = await keepBusy(data.store)
        let page = CaloriesDayViewModel(observe: { _, day in DiaryRepository(data: data).observeEntries(day: day) })

        watch { await page.start(uid: self.uid, day: self.today) }
        try await Task.sleep(for: .seconds(3))
        XCTAssertNil(page.loadedDay, "What was eaten is not known yet, so the screen still waits.")

        release()
        await pollUntil(timeout: 5) { page.loadedDay == self.today }
        XCTAssertEqual(page.entries.map(\.name), ["Soup"])
    }

    private func keepBusy(_ store: Store) async -> @Sendable () -> Void {
        let isBusy = OSAllocatedUnfairLock(initialState: true)
        let heldReaders = OSAllocatedUnfairLock(initialState: 0)
        for _ in 0..<Self.mostReadsAtOnce {
            Task.detached {
                _ = try? await store.read(ScreenQuery.unsentChanges().map { count in
                    heldReaders.withLock { $0 += 1 }
                    while isBusy.withLock({ $0 }) { Thread.sleep(forTimeInterval: 0.01) }
                    return count
                })
            }
        }
        await pollUntil(timeout: 30) { heldReaders.withLock { $0 } == Self.mostReadsAtOnce }
        return { isBusy.withLock { $0 = false } }
    }

    func test_dayThatCannotBeRead_isNotShownEmpty_andShowsItsFoodOnceItCan() async throws {
        let data = try await makeData()
        let soup = try await ownProduct("Soup", per100g: CachedMacros(kcal: 60, p: 3, f: 2, c: 7), in: data)
        try await add([(cartItem(soup), "350")], to: .lunch, on: today, in: data)
        let reads = OSAllocatedUnfairLock(initialState: 0)
        let page = CaloriesDayViewModel(observe: { _, day in
            reads.withLock { $0 += 1 }
            return DiaryRepository(data: data).observeEntries(day: day)
        })

        try changeFile("UPDATE diaryEntries SET meal = 'unreadable'")
        watch { await page.start(uid: self.uid, day: self.today) }
        await pollUntil(timeout: 10) { reads.withLock { $0 } > 1 }
        XCTAssertNil(page.loadedDay, "A day that could not be read is not an empty day.")

        try changeFile("UPDATE diaryEntries SET meal = 'lunch'")
        await pollUntil(timeout: 10) { page.loadedDay == self.today }
        XCTAssertEqual(page.entries.map(\.name), ["Soup"])
    }

    func test_newUser_getsTheTargetRevealShowed_andTheDiaryOpens() async throws {
        let data = try await signInThroughWelcome()
        let (gate, _) = openGate(of: data)
        let phone = await startSync(of: data)
        await pollUntil(timeout: 5) { gate.stage == .onboarding }
        let draft = OnboardingDraftViewModel()
        draft.sex = .female
        draft.dateOfBirth = try TestDates.dateOfBirth(age: 30)
        draft.heightCm = 170
        draft.currentKg = 70
        draft.activity = .light
        draft.goal = .lose
        draft.targetKg = 65
        XCTAssertEqual(draft.dailyKcal, 1800, "Reveal: 1451.5 at rest, times 1.375, less 10 %.")

        try await ProfileRepository(data: data).commitOnboarding(
            uid: server.uid,
            displayName: "Anna",
            profile: PrivateProfile(from: draft, displayName: "Anna"),
            currentWeightKg: unwrapped(draft.currentKg),
            today: .today()
        )

        await pollUntil(timeout: 5) { gate.stage == .diary }
        let remaining = try await remainingKcal(on: today, in: data)
        XCTAssertEqual(remaining, 1800, "The empty first day shows the number of Reveal.")
        let weights = await data.value(.weights)
        XCTAssertEqual(weights.map(\.kg), [70])
        await phone.sync.send()
        await waitUntilNothingWaits(on: data)
        XCTAssertEqual(server.rows(.dailyTargets).map { $0["kcal"] }, [.number(1800)])
        XCTAssertEqual(server.rows(.profiles).map { $0["displayName"] }, [.text("Anna")])
    }
}
