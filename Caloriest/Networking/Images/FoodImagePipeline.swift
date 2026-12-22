import Foundation
import Nuke
import SwiftUI

nonisolated enum FoodImageCachePolicy {

    static let proxyHost = "caloriest-api.comeodore.services"

    nonisolated static func isProxyHosted(_ url: URL) -> Bool {
        guard let host = url.host()?.lowercased() else { return false }
        return host == proxyHost
    }

    nonisolated static func proxyImageURL(slug: String) -> String {
        "https://\(proxyHost)/v1/image/\(slug)"
    }

    nonisolated static func requestOptions(for url: URL) -> ImageRequest.Options {
        isProxyHosted(url) ? [] : [.disableDiskCacheReads, .disableDiskCacheWrites]
    }
}

nonisolated enum FoodImageVariant {
    case chip
    case hero

    var targetPixels: CGSize {
        switch self {
        case .chip: CGSize(width: 192, height: 192)
        case .hero: CGSize(width: 720, height: 720)
        }
    }
}

nonisolated enum FoodImageDisplayStyle {
    case packshot
    case photo

    static func resolved(for url: URL) -> FoodImageDisplayStyle {
        RecipeImageURL.isUserPhoto(url) ? .photo : .packshot
    }
}

enum FoodImagePipeline {

    private static let diskCacheSizeLimit = 100 * 1024 * 1024

    nonisolated(unsafe) static let shared: ImagePipeline = {
        var configuration = ImagePipeline.Configuration.withDataCache(
            name: "com.caloriest.food-images",
            sizeLimit: diskCacheSizeLimit
        )
        configuration.dataCachePolicy = .storeAll
        configuration.isStoringPreviewsInMemoryCache = true
        return ImagePipeline(configuration: configuration)
    }()

    nonisolated static func request(
        for url: URL,
        variant: FoodImageVariant = .chip,
        priority: ImageRequest.Priority = .normal
    ) -> ImageRequest {
        var urlRequest = URLRequest(url: url)
        if FoodImageCachePolicy.isProxyHosted(url) {
            urlRequest.allHTTPHeaderFields = ProxyAPI.contractHeaders
        }
        return ImageRequest(
            urlRequest: urlRequest,
            processors: processors(for: url, variant: variant),
            priority: priority,
            options: FoodImageCachePolicy.requestOptions(for: url)
        )
    }

    static func image(
        for request: ImageRequest,
        in pipeline: ImagePipeline = shared,
        pause: (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
        onFailure: () -> Void
    ) async throws -> UIImage {
        var attempt = 0
        while true {
            do {
                return try await pipeline.image(for: request)
            } catch {
                try Task.checkCancellation()
                onFailure()
                guard let delay = FoodImageRetry.pause(after: error, attempt: attempt) else { throw error }
                try await pause(delay)
                attempt += 1
            }
        }
    }

    nonisolated static func bridgeCache(from sourceURLString: String?, to targetURLString: String?) {
        guard
            let targetURLString,
            targetURLString != sourceURLString,
            let target = URL(string: targetURLString) else { return }
        let targetRequest = request(for: target)
        if shared.cache[targetRequest] == nil, let container = cachedContainer(for: sourceURLString) {
            shared.cache[targetRequest] = container
        }
        Task { _ = try? await shared.data(for: targetRequest) }
    }

    nonisolated static func seedCache(_ image: PlatformImage, for urlString: String?, variant: FoodImageVariant = .chip) {
        guard let urlString, let url = URL(string: urlString) else { return }
        let seededRequest = request(for: url, variant: variant)
        guard shared.cache[seededRequest] == nil else { return }
        let processed = processors(for: url, variant: variant).reduce(image) { current, processor in
            processor.process(current) ?? current
        }
        shared.cache[seededRequest] = ImageContainer(image: processed)
    }

    private nonisolated static func processors(
        for url: URL,
        variant: FoodImageVariant
    ) -> [any ImageProcessing] {
        switch FoodImageDisplayStyle.resolved(for: url) {
        case .packshot:
            [
                PackshotTrimProcessor(),
                ImageProcessors.Resize(
                    size: variant.targetPixels,
                    unit: .pixels,
                    contentMode: .aspectFit,
                    upscale: false
                )
            ]
        case .photo:
            [
                ImageProcessors.Resize(
                    size: variant.targetPixels,
                    unit: .pixels,
                    contentMode: .aspectFill,
                    upscale: false
                )
            ]
        }
    }

    private nonisolated static func cachedContainer(for urlString: String?) -> ImageContainer? {
        guard let urlString, let url = URL(string: urlString) else { return nil }
        return shared.cache[request(for: url)]
    }
}

private struct FoodImageAttempt: Hashable {
    let url: URL
    let round: Int
}

struct FoodImageView<Placeholder: View>: View {

    let url: URL
    let inset: CGFloat
    let radius: CGFloat
    var variant: FoodImageVariant = .chip
    var loadingFill: Color = AppColor.photoChipBackground
    @ViewBuilder let placeholder: () -> Placeholder

    @State private var loadedByURL: [URL: UIImage] = [:]
    @State private var failedURL: URL?
    @State private var round = 0

    var body: some View {
        ZStack {
            base
            phaseContent
        }
        .task(id: FoodImageAttempt(url: url, round: round)) { await load() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            if failedURL == url { round += 1 }
        }
    }

    private var base: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(phase == Self.failedPhase ? Color.clear : loadingFill)
            .animation(AppMotion.ease(duration: AppMotion.Duration.foodImageFade), value: phase)
    }

    private var phaseContent: some View {
        ZStack {
            if let image = displayImage {
                loadedImage(Image(uiImage: image))
                    .transition(.opacity)
            } else if failedURL == url {
                placeholder()
                    .transition(.opacity)
            } else {
                loadingIndicator
                    .transition(.opacity)
            }
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.foodImageFade), value: phase)
    }

    private var request: ImageRequest {
        FoodImagePipeline.request(for: url, variant: variant)
    }

    private var displayStyle: FoodImageDisplayStyle {
        .resolved(for: url)
    }

    private var displayImage: UIImage? {
        if let loaded = loadedByURL[url] { return loaded }
        if let cached = FoodImagePipeline.shared.cache[request]?.image { return cached }
        if variant == .hero {
            let chipRequest = FoodImagePipeline.request(for: url, variant: .chip)
            return FoodImagePipeline.shared.cache[chipRequest]?.image
        }
        return nil
    }

    private static var failedPhase: Int { 1 }

    private var phase: Int {
        if displayImage != nil { return 2 }
        if failedURL == url { return Self.failedPhase }
        return 0
    }

    private func load() async {
        if loadedByURL[url] != nil { return }
        if let cached = FoodImagePipeline.shared.cache[request]?.image {
            loadedByURL = [url: cached]
            return
        }
        let target = url
        guard let image = try? await FoodImagePipeline.image(for: request, onFailure: { failedURL = target }) else { return }
        loadedByURL = [target: image]
    }

    @ViewBuilder
    private func loadedImage(_ image: Image) -> some View {
        switch displayStyle {
        case .packshot:
            ZStack {
                AppColor.photoChipBackground
                image
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .padding(inset)
            }
        case .photo:
            Color.clear
                .overlay {
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                }
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        }
    }

    private var loadingIndicator: some View {
        ProgressView()
            .progressViewStyle(.circular)
            .tint(AppColor.photoChipSpinner)
            .controlSize(variant == .hero ? .large : .regular)
    }
}
