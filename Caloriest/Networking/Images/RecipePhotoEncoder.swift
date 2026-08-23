import UIKit

nonisolated enum RecipePhotoEncoder {

    static let maxLongestSidePixels: CGFloat = 1440
    static let jpegQuality: CGFloat = 0.8

    static func jpegData(from image: UIImage) -> Data? {
        downscaled(image).jpegData(compressionQuality: jpegQuality)
    }

    static func downscaled(_ image: UIImage) -> UIImage {
        let pixels = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let longest = max(pixels.width, pixels.height)
        guard longest > 0 else { return image }
        let ratio = min(1, maxLongestSidePixels / longest)
        let target = CGSize(
            width: max(1, (pixels.width * ratio).rounded()),
            height: max(1, (pixels.height * ratio).rounded())
        )
        let format = UIGraphicsImageRendererFormat.preferred()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }
}
