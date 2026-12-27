import Foundation
import Nuke

final nonisolated class FoodImagePrefetcher {

    private let prefetcher: ImagePrefetcher

    init() {
        prefetcher = ImagePrefetcher(pipeline: FoodImagePipeline.shared)
        prefetcher.priority = .low
    }

    func prefetch(urls: [URL]) {
        prefetcher.stopPrefetching()
        guard !urls.isEmpty else { return }
        let requests = urls.map { FoodImagePipeline.request(for: $0, priority: .low) }
        prefetcher.startPrefetching(with: requests)
    }

    func stop() {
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

    nonisolated static func imageURLs(from hits: [FoodSearchHit], limit: Int) -> [URL] {
        imageURLs(from: Array(hits.prefix(limit)))
    }

    nonisolated static func imageURLs(from foods: [Food]) -> [URL] {
        var seen = Set<String>()
        var result: [URL] = []
        for food in foods {
            guard let raw = food.imageURL?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
                continue
            }
            guard seen.insert(raw).inserted, let url = URL(string: raw) else { continue }
            result.append(url)
        }
        return result
    }

    nonisolated static func imageURLs(from entries: [DiaryEntry]) -> [URL] {
        var seen = Set<String>()
        var result: [URL] = []
        for entry in entries {
            guard let raw = entry.imageURL?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
                continue
            }
            guard seen.insert(raw).inserted, let url = URL(string: raw) else { continue }
            result.append(url)
        }
        return result
    }
}
