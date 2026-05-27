import CaloriestShared
import Foundation
import os.log

enum UITestEnvironment {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "App.Lifecycle")

    static var isRunningUITests: Bool {
        argument(.uiTesting)
    }

    static var shouldResetState: Bool {
        argument(.resetState)
    }

    static var shouldDisableAnimations: Bool {
        argument(.disableAnimations)
    }

    static var shouldSkipOnboarding: Bool {
        argument(.skipOnboarding)
    }

    static var isMockSignedIn: Bool {
        argument(.mockSignedIn)
    }

    static var isMockSignedOut: Bool {
        argument(.mockSignedOut)
    }

    static var shouldBypassFirebase: Bool {
        argument(.bypassFirebase)
    }

    static var shouldSeedDiaryFixture: Bool {
        argument(.seedDiaryFixture)
    }

    static var mockUsernameAvailable: Bool {
        argument(.mockUsernameAvailable)
    }

    static var mockUid: String? {
        environment(.mockUid)
    }

    static var mockUsername: String? {
        environment(.mockUsername)
    }

    static var mockDisplayName: String? {
        environment(.mockDisplayName)
    }

    static var mockProfileComplete: Bool? {
        guard let raw = environment(.mockProfileCompleteRaw)?.lowercased() else { return nil }
        return raw == "true" || raw == "yes" || raw == "1"
    }

    static var fixedNow: Date? {
        guard let iso = environment(.fixedNowISO) else { return nil }
        return ISO8601DateFormatter().date(from: iso)
    }

    static func logSnapshot() {
        guard isRunningUITests else { return }
        let args = ProcessInfo.processInfo.arguments
            .filter { $0.hasPrefix("--") }
            .joined(separator: " ")
        logger.info("UITest snapshot — args: \(args, privacy: .public)")
    }

    private static func argument(_ key: UITestLaunchArgument) -> Bool {
        ProcessInfo.processInfo.arguments.contains(key.rawValue)
    }

    private static func environment(_ key: UITestLaunchEnvironment) -> String? {
        let raw = ProcessInfo.processInfo.environment[key.rawValue]
        guard let raw, !raw.isEmpty else { return nil }
        return raw
    }
}
