import Nuke
import XCTest
@testable import Caloriest

@MainActor
final class FoodImagePipelineTests: BaseTestCase {

    private func makeImage() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 2, height: 2)).image { _ in }
    }

    private func makeContainer() -> (image: UIImage, container: ImageContainer) {
        let image = makeImage()
        return (image, ImageContainer(image: image))
    }

    func test_bridgeCache_targetNotCached_copiesSourceContainerIntoTarget() throws {
        let sourceURLString = "https://fake-bridge-test.example/copiesSourceContainerIntoTarget/source.jpg"
        let targetURLString = "https://fake-bridge-test.example/copiesSourceContainerIntoTarget/target.jpg"
        let sourceURL = try XCTUnwrap(URL(string: sourceURLString))
        let targetURL = try XCTUnwrap(URL(string: targetURLString))
        let (sourceImage, sourceContainer) = makeContainer()
        FoodImagePipeline.shared.cache[FoodImagePipeline.request(for: sourceURL)] = sourceContainer

        FoodImagePipeline.bridgeCache(from: sourceURLString, to: targetURLString)

        let targetContainer = FoodImagePipeline.shared.cache[FoodImagePipeline.request(for: targetURL)]
        XCTAssertTrue(
            targetContainer?.image === sourceImage,
            "bridgeCache must copy the memory-cached processed ImageContainer from the source request key into the " +
                "target request key when the target is not already cached. Catches: the copy branch never running, " +
                "or copying a fresh/empty container instead of the source's actual cached image."
        )
    }
}
