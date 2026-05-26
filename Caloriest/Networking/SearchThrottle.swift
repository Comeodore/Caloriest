import Foundation
import OSLog

actor SearchThrottle {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Networking.OFF")

    private var stamps: [Date] = []
    private let limit: Int
    private let window: TimeInterval

    init(limit: Int, window: TimeInterval) {
        self.limit = limit
        self.window = window
    }

    func reserve() -> Bool {
        let now = Date()
        stamps = stamps.filter { now.timeIntervalSince($0) < window }
        guard stamps.count < limit else {
            Self.logger
                .warning(
                    "[OFF] SearchThrottle.reserve denied count=\(self.stamps.count, privacy: .public) limit=\(self.limit, privacy: .public)"
                )
            return false
        }
        stamps.append(now)
        Self.logger.info("[OFF] SearchThrottle.reserve granted remaining=\(self.limit - self.stamps.count, privacy: .public)")
        return true
    }

    func remaining() -> Int {
        let now = Date()
        stamps = stamps.filter { now.timeIntervalSince($0) < window }
        return max(0, limit - stamps.count)
    }
}
