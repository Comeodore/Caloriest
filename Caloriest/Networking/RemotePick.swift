import Foundation
import OSLog

nonisolated enum RemotePick<Picked> {

    case picked(Picked)
    case incomplete(ProductPrefill)
    case failed(message: String)
    case cancelled

    private static var logger: Logger { .caloriest(.addFood) }

    static func resolve(
        _ hit: FoodSearchHit,
        client: FoodSearchClientProtocol,
        as make: (FoodProduct) -> Picked?
    ) async -> RemotePick {
        do {
            let product = try await client.product(slug: hit.slug)
            try Task.checkCancellation()
            switch ProductLookup(product, picked: hit, as: make) {
            case let .found(picked):
                return .picked(picked)
            case let .incomplete(prefill):
                return .incomplete(prefill)
            case .notFound:
                return .incomplete(ProductPrefill(product: product, hit: hit, barcode: nil))
            case .shopSilent:
                return .failed(message: ShopSilence.lookupMessage)
            }
        } catch is CancellationError {
            return .cancelled
        } catch {
            let failure = ProxyError(error)
            logger.warning("[Search] pick failed: \(String(describing: failure), privacy: .public)")
            return .failed(message: failure.message)
        }
    }
}
