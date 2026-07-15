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
            "Task spec (image cache bridging): bridgeCache must copy the memory-cached processed ImageContainer " +
                "from the source request key into the target request key when the target is not already cached. " +
                "Catches: the copy branch never running, or copying a fresh/empty container instead of the " +
                "source's actual cached image."
        )
    }

    func test_bridgeCache_targetAlreadyCached_doesNotOverwriteExistingContainer() throws {
        let sourceURLString = "https://fake-bridge-test.example/doesNotOverwriteExistingContainer/source.jpg"
        let targetURLString = "https://fake-bridge-test.example/doesNotOverwriteExistingContainer/target.jpg"
        let sourceURL = try XCTUnwrap(URL(string: sourceURLString))
        let targetURL = try XCTUnwrap(URL(string: targetURLString))
        let (_, sourceContainer) = makeContainer()
        let (targetImage, targetContainer) = makeContainer()
        FoodImagePipeline.shared.cache[FoodImagePipeline.request(for: sourceURL)] = sourceContainer
        FoodImagePipeline.shared.cache[FoodImagePipeline.request(for: targetURL)] = targetContainer

        FoodImagePipeline.bridgeCache(from: sourceURLString, to: targetURLString)

        let resultContainer = FoodImagePipeline.shared.cache[FoodImagePipeline.request(for: targetURL)]
        XCTAssertTrue(
            resultContainer?.image === targetImage,
            "Task spec: bridgeCache copies the source container to the target key IF target not already cached — " +
                "an already-cached target must be left untouched. Catches: an unconditional overwrite clobbering " +
                "a target image that already finished loading on its own before the bridge ran."
        )
    }

    func test_bridgeCache_targetNil_doesNotTouchSourceCache() throws {
        let sourceURLString = "https://fake-bridge-test.example/doesNotTouchSourceCache/source.jpg"
        let sourceURL = try XCTUnwrap(URL(string: sourceURLString))
        let (sourceImage, sourceContainer) = makeContainer()
        FoodImagePipeline.shared.cache[FoodImagePipeline.request(for: sourceURL)] = sourceContainer

        FoodImagePipeline.bridgeCache(from: sourceURLString, to: nil)

        let resultContainer = FoodImagePipeline.shared.cache[FoodImagePipeline.request(for: sourceURL)]
        XCTAssertTrue(
            resultContainer?.image === sourceImage,
            "Task spec: bridgeCache is a no-op when target is nil — a nil target must not crash and must leave " +
                "the source's own cache entry untouched. Catches: a missing nil-target guard force-unwrapping " +
                "the target string."
        )
    }

    func test_bridgeCache_sourceNotCached_targetStaysUncached() throws {
        let sourceURLString = "https://fake-bridge-test.example/sourceNotCached/source.jpg"
        let targetURLString = "https://fake-bridge-test.example/sourceNotCached/target.jpg"
        let targetURL = try XCTUnwrap(URL(string: targetURLString))

        FoodImagePipeline.bridgeCache(from: sourceURLString, to: targetURLString)

        let resultContainer = FoodImagePipeline.shared.cache[FoodImagePipeline.request(for: targetURL)]
        XCTAssertNil(
            resultContainer,
            "Task spec: with no source container cached, bridgeCache has nothing to copy — the target must stay " +
                "uncached synchronously (the fire-and-forget warm Task is the only path that could ever populate " +
                "it, and tests must not await it). Catches: cachedContainer(for:) returning a non-nil placeholder " +
                "instead of nil for a cache miss."
        )
    }
}
