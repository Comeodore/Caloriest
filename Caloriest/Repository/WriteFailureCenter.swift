import Foundation

@Observable
final nonisolated class WriteFailureCenter {

    @MainActor static let shared = WriteFailureCenter()

    private(set) var current: WriteSubject?

    @MainActor
    func report(_ subject: WriteSubject) {
        current = subject
    }

    @MainActor
    func dismiss() {
        current = nil
    }
}
