import Foundation

enum ProxyDeadline {

    static func run<Value: Sendable>(
        _ limit: Duration,
        _ work: @escaping @MainActor () async throws -> Value
    ) async throws -> Value {
        let (answers, answer) = AsyncThrowingStream<Value, Error>.makeStream()
        let job = Task {
            do {
                try await answer.yield(work())
                answer.finish()
            } catch {
                answer.finish(throwing: error)
            }
        }
        let timer = Task {
            try await Task.sleep(for: limit)
            answer.finish(throwing: ProxyError.slow)
        }
        defer {
            job.cancel()
            timer.cancel()
        }
        for try await value in answers {
            return value
        }
        throw CancellationError()
    }
}
