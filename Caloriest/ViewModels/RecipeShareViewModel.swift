import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import OSLog
import SwiftUI
import UIKit

@Observable
final nonisolated class RecipeShareViewModel: Identifiable {

    nonisolated enum Phase: Equatable {
        case publishing
        case ready
        case offline
        case failed
    }

    private static let logger: Logger = .caloriest(.sharing)
    private static let context = CIContext()

    let id = UUID()
    let dishes: [Dish]

    private(set) var phase: Phase = .publishing
    private(set) var shareURL: URL?
    private(set) var qrImage: Image?

    private let repository: SharedRecipeRepositoryProtocol

    var recipeCount: Int {
        self.dishes.count
    }

    init(dishes: [Dish], repository: SharedRecipeRepositoryProtocol = RepositoryFactory.sharedRecipeRepository()) {
        self.dishes = dishes
        self.repository = repository
    }

    static func warm() {
        let clock = ContinuousClock()
        let start = clock.now
        _ = rasterizeQR(from: "warmup")
        let ms = shareTimingMs(clock.now - start)
        logger.info("[Sharing] QR warm done \(ms, privacy: .public)ms")
    }

    @MainActor
    func publish(uid: String) async {
        Self.logger.info("[Sharing] ShareVM.publish start recipes=\(self.dishes.count, privacy: .public)")
        let clock = ContinuousClock()
        let totalStart = clock.now
        phase = .publishing
        Self.logger.info("[Sharing] preparing-links shown")
        do {
            let repoStart = clock.now
            let url = try await repository.publish(dishes: dishes, uid: uid)
            let repoMs = shareTimingMs(clock.now - repoStart)
            shareURL = url
            let qrStart = clock.now
            let absoluteString = url.absoluteString
            qrImage = await Task.detached(priority: .userInitiated) {
                Self.renderQR(from: absoluteString)
            }.value
            let qrMs = shareTimingMs(clock.now - qrStart)
            phase = .ready
            let totalMs = shareTimingMs(clock.now - totalStart)
            Self.logger
                .info(
                    "[Sharing] ShareVM.publish timing: repo=\(repoMs, privacy: .public)ms qr=\(qrMs, privacy: .public)ms total=\(totalMs, privacy: .public)ms"
                )
            Self.logger
                .info(
                    "[Sharing] preparing-links cleared after \(totalMs, privacy: .public)ms phase=ready"
                )
            Self.logger.info("[Sharing] ShareVM.publish ready chars=\(url.absoluteString.count, privacy: .public)")
        } catch SharedRecipeError.offline {
            let totalMs = shareTimingMs(clock.now - totalStart)
            Self.logger.error("[Sharing] ShareVM.publish offline")
            Self.logger.info("[Sharing] preparing-links cleared after \(totalMs, privacy: .public)ms phase=offline")
            phase = .offline
        } catch {
            let totalMs = shareTimingMs(clock.now - totalStart)
            Self.logger.error("[Sharing] ShareVM.publish failed error=\(String(describing: error), privacy: .public)")
            Self.logger.info("[Sharing] preparing-links cleared after \(totalMs, privacy: .public)ms phase=failed")
            phase = .failed
        }
    }

    private static func renderQR(from string: String) -> Image? {
        guard let cgImage = rasterizeQR(from: string) else { return nil }
        return Image(decorative: cgImage, scale: 1, orientation: .up)
            .interpolation(.none)
    }

    private static func rasterizeQR(from string: String) -> CGImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else {
            logger.error("[Sharing] ShareVM.qr render failed")
            return nil
        }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 12, y: 12))
        guard let cgImage = context.createCGImage(scaled, from: scaled.extent) else {
            logger.error("[Sharing] ShareVM.qr rasterize failed")
            return nil
        }
        return cgImage
    }
}
