import Foundation
import OSLog

@Observable
final nonisolated class ShareImportCoordinator {

    nonisolated enum State: Equatable {
        case idle
        case pending([Dish])
        case failed(RecipeShareError)
    }

    private static let logger: Logger = .caloriest(.sharing)

    private(set) var state: State = .idle

    init() {
        Self.logger.info("[Sharing] ShareImportCoordinator.init")
    }

    var hasPendingImport: Bool {
        switch state {
        case .idle: false
        case .pending, .failed: true
        }
    }

    func handleIncoming(url: URL) -> Bool {
        guard let payload = RecipeShareLinkBuilder.parseImportURL(url) else {
            Self.logger.info("[Sharing] handleIncoming(url) not an import URL — passing through")
            return false
        }
        Self.logger.info("[Sharing] handleIncoming(url) import URL detected chars=\(payload.count, privacy: .public)")
        decodeAndStore { try RecipeShareCodec.decode(payload) }
        return true
    }

    func handleIncoming(fileURL: URL) -> Bool {
        guard fileURL.isFileURL else { return false }
        guard fileURL.pathExtension.lowercased() == Self.recipeFileExtension else {
            Self.logger.info("[Sharing] handleIncoming(file) extension not .caloriestrecipe — passing through")
            return false
        }
        Self.logger.info("[Sharing] handleIncoming(file) .caloriestrecipe detected")
        decodeAndStore { try Self.readDishes(from: fileURL) }
        return true
    }

    func clear() {
        Self.logger.info("[Sharing] ShareImportCoordinator.clear")
        state = .idle
    }

    private func decodeAndStore(_ decode: () throws -> [Dish]) {
        do {
            let dishes = try decode()
            Self.logger.notice("[Sharing] import decoded recipes=\(dishes.count, privacy: .public)")
            state = .pending(dishes)
        } catch let error as RecipeShareError {
            Self.logger.error("[Sharing] import decode failed reason=\(String(describing: error), privacy: .public)")
            state = .failed(error)
        } catch {
            Self.logger.error("[Sharing] import decode failed reason=\(error.localizedDescription, privacy: .public)")
            state = .failed(.malformed)
        }
    }

    private static func readDishes(from fileURL: URL) throws -> [Dish] {
        let scoped = fileURL.startAccessingSecurityScopedResource()
        defer {
            if scoped {
                fileURL.stopAccessingSecurityScopedResource()
            }
        }
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            logger.error("[Sharing] import file read failed reason=\(error.localizedDescription, privacy: .public)")
            throw RecipeShareError.malformed
        }
        return try RecipeShareLinkBuilder.decode(data: data)
    }

    private static let recipeFileExtension = "caloriestrecipe"
}
