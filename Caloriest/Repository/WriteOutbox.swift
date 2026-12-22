@preconcurrency import FirebaseFirestore
import Foundation
import OSLog

nonisolated enum WriteSubject: String {
    case diary
    case product
    case recipe
    case weight
    case dailyTarget
    case plan
    case profile

    var refusalMessage: String {
        switch self {
        case .diary:
            String(localized: "A change in your diary was not accepted, so it was undone. Please make it again.")
        case .product:
            String(localized: "A change to a product was not accepted, so it was undone. Please make it again.")
        case .recipe:
            String(localized: "A change to a recipe was not accepted, so it was undone. Please make it again.")
        case .weight:
            String(localized: "Your weight was not accepted, so it was undone. Please log it again.")
        case .dailyTarget:
            String(localized: "Your new daily target was not accepted, so it was undone. Please set it again.")
        case .plan:
            String(localized: "The change to your plan was not accepted, so it was undone. Please make it again.")
        case .profile:
            String(localized: "Your profile was not accepted. Please sign out, sign in and try again.")
        }
    }
}

nonisolated struct WriteOutbox {

    private static let logger: Logger = .caloriest(.repositoryWrites)

    static let live = WriteOutbox { subject in
        Task { @MainActor in
            WriteFailureCenter.shared.report(subject)
        }
    }

    let onRefusal: @Sendable (WriteSubject) -> Void

    func receipt(
        _ subject: WriteSubject,
        _ operation: String,
        ignoring ignoredCode: FirestoreErrorCode.Code? = nil,
        acknowledged: (@Sendable () -> Void)? = nil
    ) -> @Sendable (Error?) -> Void {
        #if DEBUG
        simulateRefusalIfDemanded(subject)
        #endif
        return { error in
            guard let error = error as NSError? else {
                Self.logger.info("[Write] \(operation, privacy: .public) acknowledged")
                acknowledged?()
                return
            }
            let code = error.domain == FirestoreErrorDomain ? FirestoreErrorCode.Code(rawValue: error.code) : nil
            if code == .cancelled || (code != nil && code == ignoredCode) {
                Self.logger.info("[Write] \(operation, privacy: .public) dropped code=\(error.code, privacy: .public)")
                return
            }
            Self.logger
                .error(
                    "[Write] \(operation, privacy: .public) refused domain=\(error.domain, privacy: .public) code=\(error.code, privacy: .public) msg=\(error.localizedDescription, privacy: .public)"
                )
            onRefusal(subject)
        }
    }

    #if DEBUG
    private func simulateRefusalIfDemanded(_ subject: WriteSubject) {
        guard DemoMode.refusesWrites else { return }
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            onRefusal(subject)
        }
    }
    #endif
}
