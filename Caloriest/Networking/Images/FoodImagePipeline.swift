import Foundation
import Nuke
import NukeUI
import OSLog
import SwiftUI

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
}

struct FoodImageView: View {

    let url: URL
    let inset: CGFloat

    var body: some View {
        LazyImage(url: url) { state in
            if let image = state.image {
                image
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .padding(inset)
                    .transition(.opacity)
            } else {
                Color.clear
            }
        }
        .pipeline(FoodImagePipeline.shared)
        .animation(AppMotion.ease(duration: AppMotion.Duration.foodImageFade), value: url)
    }
}
