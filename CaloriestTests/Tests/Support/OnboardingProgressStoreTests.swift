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
