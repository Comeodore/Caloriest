import XCTest
@testable import Caloriest

@MainActor
final class OnboardingProgressStoreTests: BaseTestCase {

    private let suite = "OnboardingProgressStoreTests"

    private func makeDefaults() throws -> UserDefaults {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        addTeardownBlock { [suite] in
            UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite)
        }
        return defaults
    }

    private func makeProgress() -> OnboardingProgressStore.Progress {
        let draft = OnboardingDraftViewModel()
        draft.sex = .female
        draft.dateOfBirth = TestDates.dob1970
        draft.heightCm = 168
        draft.currentKg = 70.4
        draft.activity = .light
        draft.goal = .lose
        draft.targetKg = 62
        draft.paceFraction = 0.15
        return OnboardingProgressStore.Progress(answers: draft.answers, steps: [.about, .body, .activity])
    }

    func test_answersAndStep_surviveARestart() throws {
        let defaults = try makeDefaults()
        OnboardingProgressStore(uid: "ann", defaults: defaults).save(makeProgress())

        let restored = try XCTUnwrap(OnboardingProgressStore(uid: "ann", defaults: defaults).load())
        let draft = OnboardingDraftViewModel()
        draft.answers = restored.answers

        XCTAssertEqual(restored, makeProgress())
        XCTAssertEqual(draft.heightCm, 168)
        XCTAssertEqual(draft.targetKg, 62)
        XCTAssertEqual(draft.paceFraction, 0.15, accuracy: 0.0001)
        XCTAssertEqual(OnboardingRouter(path: restored.steps).currentStep, .activity)
    }

    func test_anUntouchedTarget_staysUnchosenAfterARestart_andFollowsTheWeight() throws {
        let defaults = try makeDefaults()
        let before = OnboardingDraftViewModel()
        before.goal = .lose
        before.currentKg = 84
        XCTAssertEqual(try XCTUnwrap(before.targetKg), 79, accuracy: 0.0001)
        OnboardingProgressStore(uid: "ann", defaults: defaults)
            .save(OnboardingProgressStore.Progress(answers: before.answers, steps: [.about, .body]))

        let restored = try XCTUnwrap(OnboardingProgressStore(uid: "ann", defaults: defaults).load())
        XCTAssertNil(restored.answers.targetKg)
        let after = OnboardingDraftViewModel()
        after.answers = restored.answers
        XCTAssertEqual(try XCTUnwrap(after.targetKg), 79, accuracy: 0.0001)

        after.currentKg = 90
        XCTAssertEqual(try XCTUnwrap(after.targetKg), 85, accuracy: 0.0001)
    }

    func test_answersOfOneAccount_areNotShownToAnother() throws {
        let defaults = try makeDefaults()
        OnboardingProgressStore(uid: "ann", defaults: defaults).save(makeProgress())

        XCTAssertNil(OnboardingProgressStore(uid: "bob", defaults: defaults).load())
    }

    func test_clear_removesTheAnswers() throws {
        let store = try OnboardingProgressStore(uid: "ann", defaults: makeDefaults())
        store.save(makeProgress())
        store.clear()

        XCTAssertNil(store.load())
    }

    func test_unreadableProgress_startsFromTheBeginning() throws {
        let defaults = try makeDefaults()
        defaults.set(Data("nonsense".utf8), forKey: "onboardingProgress.ann")

        XCTAssertNil(OnboardingProgressStore(uid: "ann", defaults: defaults).load())
    }
}
