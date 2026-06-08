import CaloriestShared
import Foundation
import OSLog

nonisolated enum SearchError: Error, Equatable {
    case offline
    case unreachable
    case generic

    init(_ source: FoodSearchError) {
        switch source {
        case .offline: self = .offline
        case .proxyUnavailable: self = .unreachable
        case .malformed, .unknown: self = .generic
        }
    }

    var message: String {
        switch self {
        case .offline:
            "You're offline. Library, Recent, and Favorites still work."
        case .unreachable:
            "Couldn't reach the food service. Try again."
        case .generic:
            "Couldn't load results. Try again."
        }
    }
}

@Observable
final nonisolated class SearchViewModel {

    private static let logger: Logger = .caloriest(.addFood)

    var typed: String = ""
    var committedQuery: String = ""
    var searched: Bool = false
    var tab: SearchTab = .library
    var remoteResults: [FoodSearchHit] = []
    var searchLoading: Bool = false
    var searchError: SearchError?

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
        remoteResults = []
        searchError = nil
    }

    func onTabChange(_ next: SearchTab) {
        guard next != tab else { return }
        Self.logger.info("[AddFood] SearchView.tabChange: \(self.tab.rawValue, privacy: .public) → \(next.rawValue, privacy: .public)")
        tab = next
    }

    func runSearch(client: FoodSearchClientProtocol) {
        let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        searchTask?.cancel()
        committedQuery = trimmed
        searched = true
        searchLoading = true
        searchError = nil

        Self.logger.info("[AddFood] SearchView.runSearch start query.length=\(trimmed.count, privacy: .public)")

        searchTask = Task { [weak self] in
            await self?.executeSearch(client: client, query: trimmed)
        }
    }

    func selectRemote(hit: FoodSearchHit, client: FoodSearchClientProtocol) async -> SelectedFood? {
        Self.logger.info("[AddFood] SearchView.selectRemote slug=\(hit.slug, privacy: .public)")
        do {
            guard let product = try await client.product(slug: hit.slug, name: hit.name, brand: hit.brand) else {
                Self.logger.info("[AddFood] SearchView.selectRemote miss slug=\(hit.slug, privacy: .public)")
                return nil
            }
            guard product.found else {
                Self.logger.info("[AddFood] SearchView.selectRemote not found slug=\(hit.slug, privacy: .public)")
                return nil
            }
            return Self.makeSelectedFood(hit: hit, product: product)
        } catch is CancellationError {
            Self.logger.info("[AddFood] SearchView.selectRemote cancelled slug=\(hit.slug, privacy: .public)")
            return nil
        } catch {
            Self.logger
                .warning(
                    "[AddFood] SearchView.selectRemote error slug=\(hit.slug, privacy: .public) msg=\(error.localizedDescription, privacy: .public)"
                )
            return nil
        }
    }

    private func executeSearch(client: FoodSearchClientProtocol, query: String) async {
        do {
            let hits = try await client.search(query: query, page: 0)
            try Task.checkCancellation()
            remoteResults = hits
            searchLoading = false
            Self.logger.info("[AddFood] SearchView.runSearch success count=\(hits.count, privacy: .public)")
        } catch is CancellationError {
            Self.logger.info("[AddFood] SearchView.runSearch cancelled")
        } catch let food as FoodSearchError {
            searchError = SearchError(food)
            remoteResults = []
            searchLoading = false
            Self.logger.warning("[AddFood] SearchView.runSearch FoodSearchError: \(String(describing: food), privacy: .public)")
        } catch {
            searchError = .generic
            remoteResults = []
            searchLoading = false
            Self.logger.error("[AddFood] SearchView.runSearch error: \(error.localizedDescription, privacy: .public)")
        }
    }

    nonisolated static func makeSelectedFood(hit: FoodSearchHit, product: FoodProduct) -> SelectedFood {
        let macros = CachedMacros(
            kcal: product.per100g.kcal ?? 0,
            p: product.per100g.protein ?? 0,
            f: product.per100g.fat ?? 0,
            c: product.per100g.carbs ?? 0
        )
        return SelectedFood(
            name: product.name ?? hit.name,
            brand: product.brand ?? hit.brand,
            per100g: macros,
            defaultServingG: nil,
            isLiquid: product.isLiquid ?? hit.isLiquid ?? false,
            provenance: .remote(slug: product.slug ?? hit.slug, barcode: product.barcode)
        )
    }
}
