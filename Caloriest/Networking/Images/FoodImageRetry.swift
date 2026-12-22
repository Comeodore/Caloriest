import Foundation
import Nuke

nonisolated enum FoodImageRetry {

    private static let pauses: [Duration] = [.seconds(5), .seconds(15), .seconds(60)]
    private static let longestPause: Duration = .seconds(300)

    static func pause(after error: Error, attempt: Int) -> Duration? {
        guard mayWorkLater(error) else { return nil }
        return pauses.indices.contains(attempt) ? pauses[attempt] : longestPause
    }

    private static func mayWorkLater(_ error: Error) -> Bool {
        guard case let .dataLoadingFailed(cause)? = error as? ImagePipeline.Error else { return false }
        guard case let .statusCodeUnacceptable(status)? = cause as? DataLoader.Error else { return true }
        return status >= 500 || status == 408 || status == 429
    }
}
