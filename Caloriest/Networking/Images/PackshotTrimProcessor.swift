import CoreGraphics
import Nuke
import OSLog
import UIKit

enum PackshotTrim {

    private struct PixelBuffer {
        let data: [UInt8]
        let width: Int
        let height: Int
    }

    nonisolated static func contentBounds(
        in cgImage: CGImage,
        nearWhite: UInt8 = 245,
        alphaFloor: UInt8 = 16
    ) -> CGRect? {
        guard let buffer = rgbaBuffer(from: cgImage) else { return nil }
        let width = buffer.width
        let height = buffer.height
        let data = buffer.data
        let transparent = hasTransparency(data)

        var minX = width
        var minY = height
        var maxX = -1
        var maxY = -1

        for y in 0..<height {
            let rowStart = y * width * 4
            for x in 0..<width {
                let i = rowStart + x * 4
                let content: Bool = if transparent {
                    data[i + 3] > alphaFloor
                } else {
                    !(data[i] >= nearWhite && data[i + 1] >= nearWhite && data[i + 2] >= nearWhite)
                }
                if content {
                    if x < minX { minX = x }
                    if x > maxX { maxX = x }
                    if y < minY { minY = y }
                    if y > maxY { maxY = y }
                }
            }
        }

        guard maxX >= minX, maxY >= minY else { return nil }
        return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }

    nonisolated static func cropRect(
        contentBounds bounds: CGRect,
        imageWidth: Int,
        imageHeight: Int,
        paddingFraction: CGFloat = 0.045,
        fullFrameThreshold: CGFloat = 0.96
    ) -> CGRect? {
        let w = CGFloat(imageWidth)
        let h = CGFloat(imageHeight)
        guard w > 0, h > 0 else { return nil }
        guard !(bounds.width >= w * fullFrameThreshold && bounds.height >= h * fullFrameThreshold) else {
            return nil
        }

        let pad = (max(bounds.width, bounds.height) * paddingFraction).rounded()
        let minX = max(0, (bounds.minX - pad).rounded(.down))
        let minY = max(0, (bounds.minY - pad).rounded(.down))
        let maxX = min(w, (bounds.maxX + pad).rounded(.up))
        let maxY = min(h, (bounds.maxY + pad).rounded(.up))
        let rect = CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)

        guard rect.width > 0, rect.height > 0 else { return nil }
        guard !(rect.width >= w * fullFrameThreshold && rect.height >= h * fullFrameThreshold) else {
            return nil
        }
        return rect
    }

    private nonisolated static func rgbaBuffer(from cgImage: CGImage) -> PixelBuffer? {
        let width = cgImage.width
        let height = cgImage.height
        guard width > 0, height > 0 else { return nil }

        let bytesPerRow = width * 4
        var data = [UInt8](repeating: 0, count: height * bytesPerRow)
        let space = CGColorSpaceCreateDeviceRGB()
        let info = CGImageAlphaInfo.premultipliedLast.rawValue

        let drawn: Bool = data.withUnsafeMutableBytes { raw in
            guard let context = CGContext(
                data: raw.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: space,
                bitmapInfo: info
            ) else { return false }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }

        guard drawn else { return nil }
        return PixelBuffer(data: data, width: width, height: height)
    }

    private nonisolated static func hasTransparency(_ data: [UInt8]) -> Bool {
        var index = 3
        while index < data.count {
            if data[index] < 250 { return true }
            index += 4
        }
        return false
    }
}

struct PackshotTrimProcessor: ImageProcessing {

    nonisolated static let logger: Logger = .caloriest(.networkingImages)

    nonisolated var identifier: String {
        "caloriest.trimWhite.v1"
    }

    nonisolated func process(_ image: PlatformImage) -> PlatformImage? {
        guard let cgImage = image.cgImage else { return image }
        guard let bounds = PackshotTrim.contentBounds(in: cgImage) else { return image }
        guard let crop = PackshotTrim.cropRect(
            contentBounds: bounds,
            imageWidth: cgImage.width,
            imageHeight: cgImage.height
        ) else { return image }
        guard let cropped = cgImage.cropping(to: crop) else { return image }

        Self.logger.debug(
            "[Images] trim \(cgImage.width, privacy: .public)x\(cgImage.height, privacy: .public) → \(cropped.width, privacy: .public)x\(cropped.height, privacy: .public)"
        )
        return UIImage(cgImage: cropped, scale: image.scale, orientation: image.imageOrientation)
    }
}
