import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import OSLog
import SwiftUI
import UIKit

@Observable
final nonisolated class RecipeShareViewModel: Identifiable {

    private static let logger: Logger = .caloriest(.sharing)
    private static let context = CIContext()

    let id = UUID()
    let dishes: [Dish]

    private(set) var qrImage: Image?
    private(set) var fileURL: URL?
    private(set) var encodeFailed: Bool = false

    var recipeCount: Int {
        self.dishes.count
    }

    init(dishes: [Dish]) {
        self.dishes = dishes
    }

    func prepare() {
        Self.logger
            .info("[Sharing] ShareVM.prepare recipes=\(self.dishes.count, privacy: .public)")
        prepareQR()
        prepareFile()
    }

    private func prepareQR() {
        do {
            let url = try RecipeShareLinkBuilder.customSchemeURL(for: dishes)
            guard let image = Self.renderQR(from: url.absoluteString) else {
                Self.logger.error("[Sharing] ShareVM.qr render failed")
                encodeFailed = true
                return
            }
            qrImage = image
            Self.logger.info("[Sharing] ShareVM.qr ready chars=\(url.absoluteString.count, privacy: .public)")
        } catch let error as RecipeShareError {
            Self.logger.error("[Sharing] ShareVM.qr encode error=\(String(describing: error), privacy: .public)")
            encodeFailed = true
        } catch {
            Self.logger.error("[Sharing] ShareVM.qr unexpected error=\(error.localizedDescription, privacy: .public)")
            encodeFailed = true
        }
    }

    private func prepareFile() {
        do {
            let data = try RecipeShareLinkBuilder.payloadData(for: dishes)
            let name = dishes.count == 1 ? "Recipe.caloriestrecipe" : "Recipes.caloriestrecipe"
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
            try data.write(to: url, options: .atomic)
            fileURL = url
            Self.logger.info("[Sharing] ShareVM.file ready bytes=\(data.count, privacy: .public)")
        } catch let error as RecipeShareError {
            Self.logger.error("[Sharing] ShareVM.file encode error=\(String(describing: error), privacy: .public)")
            encodeFailed = true
        } catch {
            Self.logger.error("[Sharing] ShareVM.file write error=\(error.localizedDescription, privacy: .public)")
            encodeFailed = true
        }
    }

    private static func renderQR(from string: String) -> Image? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "H"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 12, y: 12))
        guard let cgImage = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return Image(decorative: cgImage, scale: 1, orientation: .up)
            .interpolation(.none)
    }
}
