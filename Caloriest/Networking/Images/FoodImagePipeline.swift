import Foundation
import Nuke
import OSLog
import SwiftUI

enum FoodImageCachePolicy {

    static let proxyHost = "caloriest-api.comeodore.services"

    nonisolated static func isProxyHosted(_ url: URL) -> Bool {
        guard let host = url.host()?.lowercased() else { return false }
        return host == proxyHost
    }

    nonisolated static func requestOptions(for url: URL) -> ImageRequest.Options {
        isProxyHosted(url) ? [] : [.disableDiskCacheReads, .disableDiskCacheWrites]
    }
}

enum FoodImagePipeline {

    nonisolated static let logger: Logger = .caloriest(.networkingImages)

    private static let diskCacheSizeLimit = 100 * 1024 * 1024

    nonisolated(unsafe) static let shared: ImagePipeline = {
        var configuration = ImagePipeline.Configuration.withDataCache(
            name: "com.caloriest.food-images",
            sizeLimit: diskCacheSizeLimit
        )
        configuration.dataCachePolicy = .storeAll
        configuration.isStoringPreviewsInMemoryCache = true
        logger.info("[Images] pipeline configured diskLimitMB=\(diskCacheSizeLimit / 1024 / 1024, privacy: .public)")
        return ImagePipeline(configuration: configuration)
    }()

    private static let chipTargetPixels = CGSize(width: 192, height: 192)

    nonisolated static func request(for url: URL, priority: ImageRequest.Priority = .normal) -> ImageRequest {
        ImageRequest(
            url: url,
            processors: [
                PackshotTrimProcessor(),
                ImageProcessors.Resize(
                    size: chipTargetPixels,
                    unit: .pixels,
                    contentMode: .aspectFit,
                    upscale: false
                )
            ],
            priority: priority,
            options: FoodImageCachePolicy.requestOptions(for: url)
        )
    }
}

struct FoodImageView<Placeholder: View>: View {

    let url: URL
    let inset: CGFloat
    let radius: CGFloat
    @ViewBuilder let placeholder: () -> Placeholder

    @State private var loadedByURL: [URL: UIImage] = [:]
    @State private var failedURL: URL?

    var body: some View {
        ZStack {
            if let image = displayImage {
                loadedImage(Image(uiImage: image))
                    .transition(.opacity)
            } else if failedURL == url {
                placeholder()
                    .transition(.opacity)
            } else {
                skeleton
                    .transition(.opacity)
            }
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.foodImageFade), value: phase)
        .task(id: url) { await load() }
    }

    private var request: ImageRequest {
        FoodImagePipeline.request(for: url)
    }

    private var displayImage: UIImage? {
        loadedByURL[url] ?? FoodImagePipeline.shared.cache[request]?.image
    }

    private var phase: Int {
        if displayImage != nil { return 2 }
        if failedURL == url { return 1 }
        return 0
    }

    private func load() async {
        if loadedByURL[url] != nil { return }
        if let cached = FoodImagePipeline.shared.cache[request]?.image {
            loadedByURL = [url: cached]
            return
        }
        let target = url
        do {
            let image = try await FoodImagePipeline.shared.image(for: request)
            loadedByURL = [target: image]
        } catch is CancellationError {
            return
        } catch {
            FoodImagePipeline.logger.debug("[Images] chip load failed url=\(target.absoluteString, privacy: .public)")
            failedURL = target
        }
    }

    private func loadedImage(_ image: Image) -> some View {
        ZStack {
            AppColor.photoChipBackground
            image
                .resizable()
                .aspectRatio(contentMode: .fit)
                .padding(inset)
        }
    }

    private var skeleton: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(AppColor.bgTint)
            .modifier(Shimmer(masksToContent: false))
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}
