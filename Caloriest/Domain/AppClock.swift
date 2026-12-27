import Foundation

nonisolated enum AppClock {

    static var checkInterval: Duration {
        #if DEBUG
        DemoMode.isActive ? .seconds(1) : .seconds(60)
        #else
        .seconds(60)
        #endif
    }

    static func now() -> Date {
        #if DEBUG
        Date().addingTimeInterval(DemoMode.clockOffset)
        #else
        Date()
        #endif
    }
}
