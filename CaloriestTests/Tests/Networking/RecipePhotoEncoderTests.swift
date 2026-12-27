import XCTest
@testable import Caloriest

@MainActor
final class RecipePhotoEncoderTests: BaseTestCase {

    private func makeImage(pointSize: CGSize, scale: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat.preferred()
        format.scale = scale
        return UIGraphicsImageRenderer(size: pointSize, format: format).image { _ in }
    }

    func test_downscaled_imageSmallerThan1440_unchanged() {
        let image = makeImage(pointSize: CGSize(width: 800, height: 600), scale: 1)

        let result = RecipePhotoEncoder.downscaled(image)

        XCTAssertEqual(result.size.width, 800, accuracy: 0.5,
                       "The encoder never upscales — an 800×600 image (longest side 800 < 1440) must pass through at " +
                           "its original pixel size.")
        XCTAssertEqual(result.size.height, 600, accuracy: 0.5,
                       "Height must be preserved unchanged alongside width when no downscale is needed.")
        XCTAssertEqual(result.scale, 1, accuracy: 0.0001,
                       "The renderer format forces the OUTPUT image to scale 1 — size in points equals size in pixels.")
    }

    func test_downscaled_portraitOver1440_capsLongestSide_preservesAspect() {
        let image = makeImage(pointSize: CGSize(width: 2000, height: 3000), scale: 1)

        let result = RecipePhotoEncoder.downscaled(image)

        XCTAssertEqual(result.size.height, 1440, accuracy: 0.5,
                       "Hand-derived: the longest side is height=3000 → ratio = 1440/3000 = 0.48 → height = 1440.")
        XCTAssertEqual(result.size.width, 960, accuracy: 0.5,
                       "Hand-derived: width = 2000×0.48 = 960, preserving the 2:3 aspect ratio as 960:1440.")
    }

    func test_downscaled_accountsForImageScale_usesPixelSizeNotPointSize() {
        let image = makeImage(pointSize: CGSize(width: 1000, height: 750), scale: 3)

        let result = RecipePhotoEncoder.downscaled(image)

        XCTAssertEqual(
            result.size.width, 1440, accuracy: 0.5,
            "The encoder accounts for UIImage.scale — pixel size = 1000×3 = 3000 wide, longest side 3000. " +
                "Hand-derived: ratio = 1440/3000 = 0.48 → width = 3000×0.48 = 1440."
        )
        XCTAssertEqual(
            result.size.height, 1080, accuracy: 0.5,
            "Hand-derived: pixel height = 750×3 = 2250 → 2250×0.48 = 1080."
        )
    }

    func test_jpegData_decodedImagePixelSize_matchesDownscaledTarget() throws {
        let image = makeImage(pointSize: CGSize(width: 3000, height: 2000), scale: 1)

        let data = try XCTUnwrap(RecipePhotoEncoder.jpegData(from: image))
        let decoded = try XCTUnwrap(UIImage(data: data))

        XCTAssertEqual(
            decoded.size.width, 1440, accuracy: 1.0,
            "The round-tripped JPEG must carry the downscaled 1440×960 pixel dimensions (UIImage(data:) decodes " +
                "at scale 1, so size in points here equals pixels), not the original 3000×2000."
        )
        XCTAssertEqual(decoded.size.height, 960, accuracy: 1.0, "Height must match the downscaled target's 960 px.")
    }
}
