import Foundation

nonisolated struct ReadinessSnapshot: Equatable {

    let isFromCache: Bool
    let isEmpty: Bool

    var isReady: Bool {
        !isFromCache || !isEmpty
    }
}
