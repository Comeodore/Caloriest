import Foundation

nonisolated enum SessionEnd: Equatable {
    case endedByServer
    case accountGone

    var notice: String {
        switch self {
        case .endedByServer:
            String(localized: "You were signed out. Your diary on this phone is kept: sign in again to continue.")
        case .accountGone:
            String(localized: "Your account was replaced or deleted, sign in again.")
        }
    }
}

nonisolated enum SessionEvents {
    private static let pipe = AsyncStream.makeStream(of: SessionEnd.self, bufferingPolicy: .bufferingNewest(1))

    static var all: AsyncStream<SessionEnd> {
        pipe.stream
    }

    static func report(_ end: SessionEnd) {
        pipe.continuation.yield(end)
    }

    static func end(status: Int?, body: Data?) -> SessionEnd? {
        switch status {
        case 410:
            return .accountGone
        case 401:
            let refusal = body.flatMap { try? JSONDecoder().decode(Refusal.self, from: $0) }
            let code = refusal?.code ?? refusal?.error
            return code == "reauth_required" ? nil : .endedByServer
        default:
            return nil
        }
    }

    private struct Refusal: Decodable {
        let code: String?
        let error: String?
    }
}
