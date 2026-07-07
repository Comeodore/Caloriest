import Foundation
import Nuke
import OSLog

final class FoodImagePrefetcher {

    private static let logger: Logger = .caloriest(.networkingImages)

    private let prefetcher: ImagePrefetcher

    init() {
        prefetcher = ImagePrefetcher(pipeline: FoodImagePipeline.shared)
        prefetcher.priority = .low
    }

    func prefetch(urls: [URL]) {
        prefetcher.stopPrefetching()
        guard !urls.isEmpty else { return }
        let requests = urls.map { FoodImagePipeline.request(for: $0, priority: .low) }
        Self.logger.debug("[Images] prefetch start count=\(requests.count, privacy: .public)")
        prefetcher.startPrefetching(with: requests)
    }

    func stop() {
        Self.logger.debug("[Images] prefetch stop")
        prefetcher.stopPrefetching()
    }

    nonisolated static func imageURLs(from hits: [FoodSearchHit]) -> [URL] {
        hits.compactMap { hit in
            guard let raw = hit.imageURL?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
                return nil
            }
            return URL(string: raw)
        }
    }
}
