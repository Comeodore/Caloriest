@preconcurrency import Alamofire
import Foundation
import OSLog

nonisolated enum SearchTab: String, CaseIterable, Identifiable {
    case library
    case recent
    case favorites

    var id: String {
        rawValue
    }

    var displayName: String {
        switch self {
        case .library: "Library"
        case .recent: "Recent"
        case .favorites: "Favorites"
        }
    }
}

@Observable
final nonisolated class SearchViewModel {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "AddFood")

    var typed: String = ""
    var committedQuery: String = ""
    var searched: Bool = false
    var tab: SearchTab = .library
    var offResults: [OFFProduct] = []
    var offLoading: Bool = false
    var offError: OFFError?

    private var searchTask: Task<Void, Never>?

    init() {
        Self.logger.info("[AddFood] SearchViewModel.init")
    }

    func clear() {
        Self.logger.info("[AddFood] SearchView.clear")
        searchTask?.cancel()
        searchTask = nil
        typed = ""
        searched = false
        offResults = []
        offError = nil
    }

    func onTabChange(_ next: SearchTab) {
        guard next != tab else { return }
        Self.logger.info("[AddFood] SearchView.tabChange: \(self.tab.rawValue, privacy: .public) → \(next.rawValue, privacy: .public)")
        tab = next
    }

    func runSearch(client: OpenFoodFactsClientProtocol) {
        let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        searchTask?.cancel()
        committedQuery = trimmed
        searched = true
        offLoading = true
        offError = nil

        Self.logger.info("[AddFood] SearchView.runSearch start query.length=\(trimmed.count, privacy: .public)")

        searchTask = Task { [weak self] in
            await self?.executeSearch(client: client, query: trimmed)
        }
    }

    private func executeSearch(client: OpenFoodFactsClientProtocol, query: String) async {
        do {
            let response = try await client.search(query: query, pageSize: 20)
            try Task.checkCancellation()
            offResults = response.products
            offLoading = false
            Self.logger.info("[AddFood] SearchView.runSearch success count=\(response.products.count, privacy: .public)")
        } catch is CancellationError {
            Self.logger.info("[AddFood] SearchView.runSearch cancelled")
        } catch let off as OFFError {
            offError = off
            offResults = []
            offLoading = false
            Self.logger.warning("[AddFood] SearchView.runSearch OFFError: \(String(describing: off), privacy: .public)")
        } catch {
            offError = .transport(message: error.localizedDescription)
            offResults = []
            offLoading = false
            Self.logger.error("[AddFood] SearchView.runSearch transport error: \(error.localizedDescription, privacy: .public)")
        }
    }
}
