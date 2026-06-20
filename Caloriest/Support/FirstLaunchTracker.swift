import Foundation
import OSLog

nonisolated enum FirstLaunchTracker {

    private static let storageKey = "lastLaunchedBuildSignature"
    private static let sentinel = "caloriest.build.signature.unavailable"
    private static let logger: Logger = .caloriest(.appLifecycle)

    static func currentBuildSignature() -> String {
        let info = Bundle.main.infoDictionary
        let shortVersion = info?["CFBundleShortVersionString"] as? String
        let bundleVersion = info?["CFBundleVersion"] as? String
        guard let shortVersion, let bundleVersion else { return sentinel }
        return "\(shortVersion)|\(bundleVersion)"
    }

    static func isFirstLaunchOfBuild(defaults: UserDefaults = .standard) -> Bool {
        defaults.string(forKey: storageKey) != currentBuildSignature()
    }

    static func persistLaunched(defaults: UserDefaults = .standard) {
        defaults.set(currentBuildSignature(), forKey: storageKey)
    }

    static func diagnose(defaults: UserDefaults = .standard) {
        let current = currentBuildSignature()
        let stored = defaults.string(forKey: storageKey)
        let decision = stored != current

        logger.notice("[App] FirstLaunch diagnose — current build signature: \(current, privacy: .public)")
        logger.notice("[App] FirstLaunch diagnose — stored build signature: \(stored ?? "<none>", privacy: .public)")
        logger.notice("[App] FirstLaunch diagnose — isFirstLaunchOfBuild decision: \(decision, privacy: .public)")
    }
}
