import Foundation
import Nuke
import NukeUI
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
        configuration.dataCachePolicy = .storeOriginalData
        configuration.isStoringPreviewsInMemoryCache = true
        logger.info("[Images] pipeline configured diskLimitMB=\(diskCacheSizeLimit / 1024 / 1024, privacy: .public)")
        return ImagePipeline(configuration: configuration)
    }()

    nonisolated static func request(for url: URL, priority: ImageRequest.Priority = .normal) -> ImageRequest {
        ImageRequest(
            url: url,
            processors: [PackshotTrimProcessor()],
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

    @State private var resolvedSynchronously = false

    var body: some View {
        LazyImage(request: request) { state in
            content(for: state)
                .onAppear { markSynchronousResolution(state) }
        }
        .pipeline(FoodImagePipeline.shared)
        .id(url)
        .onChange(of: url) { resolvedSynchronously = false }
    }

    private var request: ImageRequest {
        FoodImagePipeline.request(for: url)
    }

    @ViewBuilder
    private func content(for state: LazyImageState) -> some View {
        if let image = state.image {
            loadedImage(image)
                .transition(resolvedSynchronously ? .identity : .opacity)
                .animation(
                    resolvedSynchronously ? nil : AppMotion.ease(duration: AppMotion.Duration.foodImageFade),
                    value: state.imageContainer != nil
                )
        } else if state.error != nil {
            placeholder()
        } else {
            skeleton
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
            .modifier(ConditionalShimmer(active: true))
    }

    private func markSynchronousResolution(_ state: LazyImageState) {
        if state.image != nil, !state.isLoading {
            resolvedSynchronously = true
        }
    }
}
