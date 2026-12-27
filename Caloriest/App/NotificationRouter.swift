import Foundation

@Observable
final nonisolated class NotificationRouter {

    var weighInRequested: Bool = false

    func requestWeighIn() {
        weighInRequested = true
    }

    func clearWeighIn() {
        weighInRequested = false
    }
}
