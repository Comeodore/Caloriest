import Foundation
import Nuke
import OSLog

protocol FoodImageWarming: Sendable {
    func warm(urls: [URL], deadline: TimeInterval) async
}

struct FoodImageWarmer: FoodImageWarming {

    private static let logger: Logger = .caloriest(.networkingImages)

    func warm(urls: [URL], deadline: TimeInterval) async {
        guard !urls.isEmpty else { return }
        let count = urls.count
        let start = Date()
        Self.logger.info("[Images] warm start count=\(count, privacy: .public) deadlineMs=\(Int(deadline * 1000), privacy: .public)")

        let loadAll = Task {
            await withTaskGroup(of: Void.self) { group in
                for url in urls {
                    group.addTask {
                        _ = try? await FoodImagePipeline.shared.image(
                            for: FoodImagePipeline.request(for: url, priority: .high)
                        )
                    }
                }
            }
        }

        let gate = WarmGate()
        let deadlineTask = Task {
            try? await Task.sleep(for: .seconds(deadline))
            await gate.fire()
        }
        let completionTask = Task {
            await loadAll.value
            await gate.fire()
        }
        await gate.wait()
        deadlineTask.cancel()
        completionTask.cancel()

        Self.logger
            .info(
                "[Images] warm finish count=\(count, privacy: .public) elapsedMs=\(Int(Date().timeIntervalSince(start) * 1000), privacy: .public)"
            )
    }
}

private actor WarmGate {
    private var fired = false
    private var continuation: CheckedContinuation<Void, Never>?

    func wait() async {
        if fired { return }
        await withCheckedContinuation { continuation = $0 }
    }

    func fire() {
        guard !fired else { return }
        fired = true
        continuation?.resume()
        continuation = nil
    }
}
