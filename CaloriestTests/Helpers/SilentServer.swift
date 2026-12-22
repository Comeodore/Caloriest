import Foundation
import Network
import XCTest

final nonisolated class SilentServer {

    private let listener: NWListener
    private let queue = DispatchQueue(label: "silent-server")

    init() throws {
        listener = try NWListener(using: .tcp, on: .any)
    }

    func start() async throws -> String {
        let queue = queue
        listener.newConnectionHandler = { $0.start(queue: queue) }
        let port: NWEndpoint.Port? = await withCheckedContinuation { continuation in
            listener.stateUpdateHandler = { [listener] state in
                switch state {
                case .ready, .failed, .cancelled:
                    listener.stateUpdateHandler = nil
                    continuation.resume(returning: listener.port)
                default:
                    break
                }
            }
            listener.start(queue: queue)
        }
        return try "127.0.0.1:\(XCTUnwrap(port).rawValue)"
    }

    func stop() {
        listener.cancel()
    }
}
