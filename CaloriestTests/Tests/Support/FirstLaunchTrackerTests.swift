import XCTest
@testable import Caloriest

@MainActor
final class FirstLaunchTrackerTests: BaseTestCase {

    func test_isFirstLaunchOfBuild_emptyDefaults_returnsTrue() throws {
        let suiteName = "FirstLaunchTrackerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        XCTAssertTrue(FirstLaunchTracker.isFirstLaunchOfBuild(defaults: defaults),
                      "Spec source: isFirstLaunchOfBuild() compares the stored signature against the current one; an " +
                          "empty store has no stored signature, so the build reads as a first launch. " +
                          "Catches: stored == current short-circuit that would return false on an empty store.")
    }

    func test_isFirstLaunchOfBuild_differentStoredSignature_returnsTrue() throws {
        let suiteName = "FirstLaunchTrackerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        defaults.set("different.build|999", forKey: "lastLaunchedBuildSignature")

        XCTAssertTrue(FirstLaunchTracker.isFirstLaunchOfBuild(defaults: defaults),
                      "Spec source: isFirstLaunchOfBuild() returns true when the stored signature differs from the " +
                          "current one — e.g. after an app update. Catches: equality comparison returning false " +
                          "instead of true on mismatch.")
    }

    func test_isFirstLaunchOfBuild_afterPersist_returnsFalse() throws {
        let suiteName = "FirstLaunchTrackerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        FirstLaunchTracker.persistLaunched(defaults: defaults)

        XCTAssertFalse(FirstLaunchTracker.isFirstLaunchOfBuild(defaults: defaults),
                       "Spec source: persistLaunched() stores the current signature; immediately afterward the stored " +
                           "signature equals the current one, so the same binary reads as not-first-launch. " +
                           "Catches: persist writing a different key or writing an incorrect value.")
    }

    func test_persistLaunched_twice_remainsFalse() throws {
        let suiteName = "FirstLaunchTrackerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        FirstLaunchTracker.persistLaunched(defaults: defaults)
        FirstLaunchTracker.persistLaunched(defaults: defaults)

        XCTAssertFalse(FirstLaunchTracker.isFirstLaunchOfBuild(defaults: defaults),
                       "Spec source: multiple persistLaunched() calls are idempotent — both store the same current " +
                           "signature, so isFirstLaunchOfBuild() stays false. Catches: second persist clearing the key.")
    }
}
