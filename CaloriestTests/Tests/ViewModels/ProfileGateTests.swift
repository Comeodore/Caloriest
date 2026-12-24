import XCTest
@testable import Caloriest

@MainActor
final class ProfileGateTests: BaseTestCase {

    private func stage(
        after answers: [ProfileAnswer] = [],
        until expected: ProfileGateViewModel.Stage
    ) async -> ProfileGateViewModel {
        let (stream, continuation) = AsyncStream<ProfileAnswer>.makeStream()
        answers.forEach { continuation.yield($0) }
        return await run(ProfileGateViewModel(observe: { stream }, patience: .milliseconds(100)), until: expected)
    }

    private func run(
        _ gate: ProfileGateViewModel,
        until expected: ProfileGateViewModel.Stage
    ) async -> ProfileGateViewModel {
        let task = Task { await gate.start() }
        defer { task.cancel() }
        await pollUntil(timeout: 2) { gate.stage == expected }
        return gate
    }

    func test_noNetworkAndNothingOnThePhone_isNotANewUser() async {
        let gate = await stage(after: [.notDownloadedYet], until: .noAnswer)

        XCTAssertEqual(gate.stage, .noAnswer)
    }

    func test_newUser_startsOnboardingAtOnce() async {
        let gate = await stage(after: [.missing], until: .onboarding)

        XCTAssertEqual(gate.stage, .onboarding)
    }

    func test_lateAnswer_opensTheDiary_fromTheWaitingScreen() async {
        let (stream, continuation) = AsyncStream<ProfileAnswer>.makeStream()
        let gate = ProfileGateViewModel(observe: { stream }, patience: .milliseconds(50))
        let task = Task { await gate.start() }
        defer { task.cancel() }
        await pollUntil { gate.stage == .noAnswer }

        continuation.yield(.found)

        await pollUntil { gate.stage == .diary }
    }
}
