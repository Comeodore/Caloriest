import XCTest
@testable import Caloriest

@MainActor
final class RecipePhotoEncoderTests: BaseTestCase {

    private func makeImage(pointSize: CGSize, scale: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat.preferred()
        format.scale = scale
        return UIGraphicsImageRenderer(size: pointSize, format: format).image { _ in }
    }

    // MARK: - Constants (drift guards)

    func test_maxLongestSidePixels_is1440_expectedFromSpec() {
        XCTAssertEqual(
            RecipePhotoEncoder.maxLongestSidePixels, 1440,
            "Task spec: 'longest side ≤1440 px'. Mutant: constant drifts to 1080/2048."
        )
    }

    func test_jpegQuality_is0_8_expectedFromSpec() {
        XCTAssertEqual(
            RecipePhotoEncoder.jpegQuality, 0.8, accuracy: 0.0001,
            "Production constant for the JPEG compressionQuality used by jpegData(from:). Mutant: quality drifts, " +
                "changing upload size without anyone noticing."
        )
    }

    // MARK: - downscaled(_:) — never upscales

    func test_downscaled_imageSmallerThan1440_unchanged_expectedFromSpec() {
        let image = makeImage(pointSize: CGSize(width: 800, height: 600), scale: 1)

        let result = RecipePhotoEncoder.downscaled(image)

        XCTAssertEqual(result.size.width, 800, accuracy: 0.5,
                       "Task spec: 'never upscales' — an 800×600 image (longest side 800 < 1440) must pass through " +
                           "at its original pixel size. Mutant: an unconditional ratio computation upscales small images.")
        XCTAssertEqual(result.size.height, 600, accuracy: 0.5,
                       "Height must be preserved unchanged alongside width when no downscale is needed.")
        XCTAssertEqual(result.scale, 1, accuracy: 0.0001,
                       "The renderer format forces the OUTPUT image to scale 1 — size in points equals size in pixels.")
    }

    func test_downscaled_tinyImage_neverUpscaled_expectedFromSpec() {
        let image = makeImage(pointSize: CGSize(width: 100, height: 50), scale: 1)

        let result = RecipePhotoEncoder.downscaled(image)

        XCTAssertEqual(result.size.width, 100, accuracy: 0.5,
                       "Task spec: 'never upscales' — a 100×50 image must not be stretched up toward 1440.")
        XCTAssertEqual(result.size.height, 50, accuracy: 0.5,
                       "Height must also stay at its original 50 px, not be scaled up.")
    }

    func test_downscaled_exactlyAtBoundary1440Square_unchanged_expectedFromSpec() {
        let image = makeImage(pointSize: CGSize(width: 1440, height: 1440), scale: 1)

        let result = RecipePhotoEncoder.downscaled(image)

        XCTAssertEqual(result.size.width, 1440, accuracy: 0.5,
                       "Task spec boundary: longest side exactly 1440 is within the ≤1440 cap — ratio = min(1, " +
                           "1440/1440) = 1, so the image must pass through unchanged, not be shrunk.")
        XCTAssertEqual(result.size.height, 1440, accuracy: 0.5, "Height must equal width for a square boundary image.")
    }

    // MARK: - downscaled(_:) — longest side capped, aspect preserved

    func test_downscaled_landscapeOver1440_capsLongestSide_preservesAspect_expectedFromSpec() {
        let image = makeImage(pointSize: CGSize(width: 3000, height: 2000), scale: 1)

        let result = RecipePhotoEncoder.downscaled(image)

        XCTAssertEqual(result.size.width, 1440, accuracy: 0.5,
                       "Hand-derived: longest side 3000 → ratio = 1440/3000 = 0.48 → width = 3000×0.48 = 1440.")
        XCTAssertEqual(result.size.height, 960, accuracy: 0.5,
                       "Hand-derived: height = 2000×0.48 = 960 — aspect ratio 3000:2000 (1.5) must be preserved as " +
                           "1440:960 (also 1.5). Mutant: both dimensions capped to 1440 independently, distorting aspect.")
    }

    func test_downscaled_portraitOver1440_capsLongestSide_preservesAspect_expectedFromSpec() {
        let image = makeImage(pointSize: CGSize(width: 2000, height: 3000), scale: 1)

        let result = RecipePhotoEncoder.downscaled(image)

        XCTAssertEqual(result.size.height, 1440, accuracy: 0.5,
                       "Hand-derived: the longest side is height=3000 → ratio = 1440/3000 = 0.48 → height = 1440.")
        XCTAssertEqual(result.size.width, 960, accuracy: 0.5,
                       "Hand-derived: width = 2000×0.48 = 960, preserving the 2:3 aspect ratio as 960:1440. " +
                           "Mutant: the code always scales relative to width, ignoring which side is actually longest.")
    }

    func test_downscaled_justAboveBoundary1441_roundsHeightDown_expectedFromSpec() {
        let image = makeImage(pointSize: CGSize(width: 1441, height: 1000), scale: 1)

        let result = RecipePhotoEncoder.downscaled(image)

        XCTAssertEqual(result.size.width, 1440, accuracy: 0.5,
                       "Hand-derived: ratio = 1440/1441; width × ratio = 1441 × (1440/1441) = 1440 exactly.")
        XCTAssertEqual(result.size.height, 999, accuracy: 0.5,
                       "Hand-derived: height × ratio = 1000 × (1440/1441) = 999.306… → rounds to 999.")
    }

    // MARK: - downscaled(_:) — accounts for UIImage.scale

    func test_downscaled_accountsForImageScale_usesPixelSizeNotPointSize_expectedFromSpec() {
        let image = makeImage(pointSize: CGSize(width: 1000, height: 750), scale: 3)

        let result = RecipePhotoEncoder.downscaled(image)

        XCTAssertEqual(
            result.size.width, 1440, accuracy: 0.5,
            "Task spec: 'accounts for UIImage.scale' — pixel size = 1000×3 = 3000 wide, longest side 3000. " +
                "Hand-derived: ratio = 1440/3000 = 0.48 → width = 3000×0.48 = 1440. " +
                "Mutant: using image.size.width (1000 points) directly instead of size×scale would wrongly treat " +
                "this as already-small and skip downscaling entirely."
        )
        XCTAssertEqual(
            result.size.height, 1080, accuracy: 0.5,
            "Hand-derived: pixel height = 750×3 = 2250 → 2250×0.48 = 1080."
        )
    }

    func test_downscaled_scale2SmallPointSize_stillCappedByPixelSize_expectedFromSpec() {
        let image = makeImage(pointSize: CGSize(width: 800, height: 800), scale: 2)

        let result = RecipePhotoEncoder.downscaled(image)

        XCTAssertEqual(
            result.size.width, 1440, accuracy: 0.5,
            "Hand-derived: point size 800×800 looks under the 1440 cap, but pixel size is 800×2 = 1600 (over the " +
                "cap) — ratio = 1440/1600 = 0.9 → 1600×0.9 = 1440. " +
                "Mutant: point size used for the boundary check, incorrectly skipping the downscale for a @2x asset."
        )
        XCTAssertEqual(
            result.size.height, 1440, accuracy: 0.5,
            "The square 800×800@2x source must downscale symmetrically to 1440×1440."
        )
    }

    // MARK: - jpegData(from:)

    func test_jpegData_producesNonNilData_forOversizedImage_expectedFromSpec() {
        let image = makeImage(pointSize: CGSize(width: 2000, height: 1500), scale: 1)

        let data = RecipePhotoEncoder.jpegData(from: image)

        XCTAssertNotNil(data, "jpegData(from:) must successfully encode a downscaled oversized image to JPEG.")
        XCTAssertGreaterThan(
            data?.count ?? 0, 0,
            "The produced JPEG Data must be non-empty."
        )
    }

    func test_jpegData_decodedImagePixelSize_matchesDownscaledTarget_expectedFromSpec() throws {
        let image = makeImage(pointSize: CGSize(width: 3000, height: 2000), scale: 1)

        let data = try XCTUnwrap(RecipePhotoEncoder.jpegData(from: image))
        let decoded = try XCTUnwrap(UIImage(data: data))

        XCTAssertEqual(
            decoded.size.width, 1440, accuracy: 1.0,
            "The round-tripped JPEG must carry the downscaled 1440×960 pixel dimensions (UIImage(data:) decodes " +
                "at scale 1, so size in points here equals pixels), not the original 3000×2000. " +
                "Mutant: jpegData encodes the original un-downscaled image."
        )
        XCTAssertEqual(decoded.size.height, 960, accuracy: 1.0, "Height must match the downscaled target's 960 px.")
    }
}
