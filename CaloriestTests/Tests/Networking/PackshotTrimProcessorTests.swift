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

    func test_cropRect_leavesAMarginAroundTheProduct() throws {
        let bounds = CGRect(x: 100, y: 50, width: 100, height: 200)
        let crop = try XCTUnwrap(PackshotTrim.cropRect(contentBounds: bounds, imageWidth: 350, imageHeight: 350))
        XCTAssertEqual(
            crop,
            CGRect(x: 91, y: 41, width: 118, height: 218),
            "padding = round(0.045 × max(100,200)) = 9 per side; catches the wrong padding-basis dimension or a bad rounding direction"
        )
    }
}
