import CoreGraphics
import XCTest
@testable import Caloriest

private struct RGBA {
    let r: UInt8
    let g: UInt8
    let b: UInt8
    let a: UInt8
}

@MainActor
final class PackshotTrimProcessorTests: BaseTestCase {

    private func makeImage(
        width: Int,
        height: Int,
        background: RGBA,
        contentRect: CGRect? = nil,
        content: RGBA = RGBA(r: 0, g: 0, b: 0, a: 255)
    ) throws -> CGImage {
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let i = (y * width + x) * 4
                pixels[i] = background.r
                pixels[i + 1] = background.g
                pixels[i + 2] = background.b
                pixels[i + 3] = background.a
            }
        }
        if let rect = contentRect {
            for y in Int(rect.minY)..<Int(rect.maxY) {
                for x in Int(rect.minX)..<Int(rect.maxX) {
                    let i = (y * width + x) * 4
                    pixels[i] = content.r
                    pixels[i + 1] = content.g
                    pixels[i + 2] = content.b
                    pixels[i + 3] = content.a
                }
            }
        }
        let provider = try XCTUnwrap(CGDataProvider(data: Data(pixels) as CFData))
        let image = CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
        return try XCTUnwrap(image)
    }

    func test_contentBounds_whiteBackgroundAsymmetricDarkBlock_returnsExactTopLeftRect() throws {
        let image = try makeImage(
            width: 100,
            height: 200,
            background: RGBA(r: 255, g: 255, b: 255, a: 255),
            contentRect: CGRect(x: 30, y: 10, width: 40, height: 20),
            content: RGBA(r: 0, g: 0, b: 0, a: 255)
        )
        let bounds = try XCTUnwrap(PackshotTrim.contentBounds(in: image))
        XCTAssertEqual(
            bounds,
            CGRect(x: 30, y: 10, width: 40, height: 20),
            "catches a vertical buffer-orientation flip or an off-by-one on the inclusive min/max scan"
        )
    }

    func test_contentBounds_transparentBackgroundAsymmetricNearWhiteBlock_returnsExactTopLeftRect() throws {
        let image = try makeImage(
            width: 100,
            height: 200,
            background: RGBA(r: 0, g: 0, b: 0, a: 0),
            contentRect: CGRect(x: 5, y: 150, width: 60, height: 40),
            content: RGBA(r: 250, g: 250, b: 250, a: 255)
        )
        let bounds = try XCTUnwrap(PackshotTrim.contentBounds(in: image))
        XCTAssertEqual(
            bounds,
            CGRect(x: 5, y: 150, width: 60, height: 40),
            "near-white content on purpose: catches the transparent PNG being misrouted through the near-white branch, plus a vertical flip"
        )
    }

    func test_contentBounds_allWhiteImage_returnsNil() throws {
        let image = try makeImage(width: 50, height: 50, background: RGBA(r: 255, g: 255, b: 255, a: 255))
        XCTAssertNil(
            PackshotTrim.contentBounds(in: image),
            "catches an inverted near-white comparison that would flag pure white as content"
        )
    }

    func test_contentBounds_fullyTransparentImage_returnsNil() throws {
        let image = try makeImage(width: 50, height: 50, background: RGBA(r: 0, g: 0, b: 0, a: 0))
        XCTAssertNil(
            PackshotTrim.contentBounds(in: image),
            "catches an inverted alphaFloor comparison that would flag fully-transparent pixels as content"
        )
    }

    func test_contentBounds_fullBleedContent_returnsFullImageRect() throws {
        let image = try makeImage(width: 40, height: 40, background: RGBA(r: 10, g: 20, b: 30, a: 255))
        let bounds = try XCTUnwrap(PackshotTrim.contentBounds(in: image))
        XCTAssertEqual(
            bounds,
            CGRect(x: 0, y: 0, width: 40, height: 40),
            "catches a wrong initial min/max seed that shrinks the scanned box"
        )
    }

    func test_contentBounds_pixelAtExactly245_isTreatedAsBackground_returnsNil() throws {
        let image = try makeImage(width: 20, height: 20, background: RGBA(r: 245, g: 245, b: 245, a: 255))
        XCTAssertNil(
            PackshotTrim.contentBounds(in: image),
            "245 is the documented near-white floor (>= 245 is background); catches >= flipped to >"
        )
    }

    func test_contentBounds_pixelAtExactly244_isTreatedAsContent_returnsRect() throws {
        let image = try makeImage(
            width: 20,
            height: 20,
            background: RGBA(r: 255, g: 255, b: 255, a: 255),
            contentRect: CGRect(x: 7, y: 7, width: 6, height: 6),
            content: RGBA(r: 244, g: 244, b: 244, a: 255)
        )
        let bounds = try XCTUnwrap(PackshotTrim.contentBounds(in: image))
        XCTAssertEqual(
            bounds,
            CGRect(x: 7, y: 7, width: 6, height: 6),
            "244 sits one below the 245 near-white floor; catches the boundary being off by one"
        )
    }

    func test_contentBounds_pixelsAtRGB240_areTreatedAsContent_returnsRect() throws {
        let image = try makeImage(
            width: 20,
            height: 20,
            background: RGBA(r: 255, g: 255, b: 255, a: 255),
            contentRect: CGRect(x: 7, y: 7, width: 6, height: 6),
            content: RGBA(r: 240, g: 240, b: 240, a: 255)
        )
        let bounds = try XCTUnwrap(PackshotTrim.contentBounds(in: image))
        XCTAssertEqual(
            bounds,
            CGRect(x: 7, y: 7, width: 6, height: 6),
            "catches a threshold so loose it only fires on pure black/near-zero content"
        )
    }

    func test_cropRect_paddingMath_100x200BoxIn350x350Image_expandsBySpecPadding() throws {
        let bounds = CGRect(x: 100, y: 50, width: 100, height: 200)
        let crop = try XCTUnwrap(PackshotTrim.cropRect(contentBounds: bounds, imageWidth: 350, imageHeight: 350))
        XCTAssertEqual(
            crop,
            CGRect(x: 91, y: 41, width: 118, height: 218),
            "padding = round(0.045 × max(100,200)) = 9 per side; catches the wrong padding-basis dimension or a bad rounding direction"
        )
    }

    func test_cropRect_clampsAtImageEdge_whenContentTouchesTopLeftBorder() throws {
        let bounds = CGRect(x: 0, y: 0, width: 50, height: 50)
        let crop = try XCTUnwrap(PackshotTrim.cropRect(contentBounds: bounds, imageWidth: 200, imageHeight: 200))
        XCTAssertEqual(
            crop,
            CGRect(x: 0, y: 0, width: 52, height: 52),
            "padding would push minX/minY negative; catches a missing max(0, …) clamp"
        )
        XCTAssertTrue(
            CGRect(x: 0, y: 0, width: 200, height: 200).contains(crop),
            "the crop rect must never exceed the image bounds"
        )
    }

    func test_cropRect_clampsAtImageEdge_whenContentTouchesBottomRightBorder() throws {
        let bounds = CGRect(x: 170, y: 180, width: 30, height: 20)
        let crop = try XCTUnwrap(PackshotTrim.cropRect(contentBounds: bounds, imageWidth: 200, imageHeight: 200))
        XCTAssertEqual(
            crop,
            CGRect(x: 169, y: 179, width: 31, height: 21),
            "padding would push maxX/maxY past the image edge; catches a missing min(imageSize, …) clamp"
        )
        XCTAssertLessThanOrEqual(crop.maxX, 200, "never upscale beyond the source width")
        XCTAssertLessThanOrEqual(crop.maxY, 200, "never upscale beyond the source height")
    }

    func test_cropRect_emptyContentBox_returnsNil() {
        let bounds = CGRect(x: 10, y: 10, width: 0, height: 0)
        XCTAssertNil(
            PackshotTrim.cropRect(contentBounds: bounds, imageWidth: 100, imageHeight: 100),
            "catches a missing empty-box guard that would return a degenerate zero-size rect instead of nil"
        )
    }

    func test_cropRect_contentCoveringAtLeast96PercentBothDimensions_returnsNil() {
        let bounds = CGRect(x: 2, y: 2, width: 396, height: 396)
        XCTAssertNil(
            PackshotTrim.cropRect(contentBounds: bounds, imageWidth: 400, imageHeight: 400),
            "396/400 = 0.99 clears the 0.96 fullFrameThreshold on both axes; catches an inverted threshold comparison"
        )
    }

    func test_cropRect_onlyOneDimensionExceedsFullFrameThreshold_doesNotReturnNil() throws {
        let bounds = CGRect(x: 2, y: 100, width: 396, height: 200)
        let crop = try XCTUnwrap(PackshotTrim.cropRect(contentBounds: bounds, imageWidth: 400, imageHeight: 400))
        XCTAssertEqual(
            crop,
            CGRect(x: 0, y: 82, width: 400, height: 236),
            "width alone clears 96% but height (236/400 = 0.59) does not; catches an OR used instead of AND on the full-frame guard"
        )
    }

    func test_cropRect_fedFromFullBleedContentBounds_returnsNil() throws {
        let image = try makeImage(width: 40, height: 40, background: RGBA(r: 10, g: 20, b: 30, a: 255))
        let bounds = try XCTUnwrap(PackshotTrim.contentBounds(in: image))
        XCTAssertNil(
            PackshotTrim.cropRect(contentBounds: bounds, imageWidth: 40, imageHeight: 40),
            "a full-bleed contentBounds result must be recognised as full-frame and crop to nil (keep original)"
        )
    }
}
