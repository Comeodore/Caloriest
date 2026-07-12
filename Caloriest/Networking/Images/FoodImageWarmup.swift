import Foundation
import Nuke

protocol FoodImageWarming: Sendable {
    func warm(urls: [URL], deadline: TimeInterval) async
}

struct FoodImageWarmer: FoodImageWarming {

    func warm(urls: [URL], deadline: TimeInterval) async {
        guard !urls.isEmpty else { return }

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
