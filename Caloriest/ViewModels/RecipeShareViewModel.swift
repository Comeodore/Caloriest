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
        _ = rasterizeQR(from: "warmup")
    }

    @MainActor
    func publish(uid: String) async {
        phase = .publishing
        do {
            let url = try await repository.publish(dishes: dishes, uid: uid)
            shareURL = url
            let absoluteString = url.absoluteString
            qrImage = await Task.detached(priority: .userInitiated) {
                Self.renderQR(from: absoluteString)
            }.value
            phase = .ready
        } catch SharedRecipeError.offline {
            Self.logger.error("[Sharing] ShareVM.publish offline")
            phase = .offline
        } catch {
            Self.logger.error("[Sharing] ShareVM.publish failed error=\(String(describing: error), privacy: .public)")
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
