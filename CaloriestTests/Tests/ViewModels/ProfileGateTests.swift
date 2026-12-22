@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class ProfileGateTests: OfflineFirestoreTestCase {

    private func stage(
        after answers: [UserAnswer] = [],
        until expected: ProfileGateViewModel.Stage
    ) async -> ProfileGateViewModel {
        let (stream, continuation) = AsyncStream<UserAnswer>.makeStream()
        answers.forEach { continuation.yield($0) }
        return await run(ProfileGateViewModel(observe: { _ in stream }, patience: .milliseconds(100)), until: expected)
    }

    private func stageFromDatabase(until expected: ProfileGateViewModel.Stage) async -> ProfileGateViewModel {
        let repository = ProfileRepository(db: db)
        let gate = ProfileGateViewModel(observe: { repository.observeUser(uid: $0) }, patience: .milliseconds(600))
        return await run(gate, until: expected)
    }

    private func run(
        _ gate: ProfileGateViewModel,
        until expected: ProfileGateViewModel.Stage
    ) async -> ProfileGateViewModel {
        let task = Task { await gate.start(uid: uid) }
        defer { task.cancel() }
        await pollUntil(timeout: 2) { gate.stage == expected }
        return gate
    }

    func test_noNetworkAndNothingOnThePhone_isNotANewUser() async {
        let gate = await stageFromDatabase(until: .noAnswer)

        XCTAssertEqual(gate.stage, .noAnswer)
    }

    func test_unreadableProfile_isNotANewUser() async {
        FirestorePaths.userDoc(db, uid).setData(["profileComplete": "yes"], completion: nil)

        let gate = await stageFromDatabase(until: .unreadable)

        XCTAssertEqual(gate.stage, .unreadable)
    }

    func test_profileOnThePhone_opensTheDiary_withoutANetwork() async {
        FirestorePaths.userDoc(db, uid).setData(["profileComplete": true, "displayName": "Ann"], completion: nil)

        let gate = await stageFromDatabase(until: .diary)

        XCTAssertEqual(gate.user?.displayName, "Ann")
    }

    func test_newUser_startsOnboardingAtOnce() async {
        let gate = await stage(after: [.missing], until: .onboarding)

        XCTAssertEqual(gate.stage, .onboarding)
    }

    func test_lateAnswer_opensTheDiary_fromTheWaitingScreen() async {
        let (stream, continuation) = AsyncStream<UserAnswer>.makeStream()
        let gate = ProfileGateViewModel(observe: { _ in stream }, patience: .milliseconds(50))
        let task = Task { await gate.start(uid: uid) }
        defer { task.cancel() }
        await pollUntil { gate.stage == .noAnswer }

        continuation.yield(.found(AppUser(profileComplete: true)))

        await pollUntil { gate.stage == .diary }
    }

    func test_openDiary_staysOpen_whenALaterAnswerIsUnreadable() async {
        let gate = await stage(after: [.found(AppUser(profileComplete: true)), .unreadable], until: .diary)

        await Task.yield()
        XCTAssertEqual(gate.stage, .diary)
    }
}
