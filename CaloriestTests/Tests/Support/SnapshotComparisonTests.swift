import SnapshotTesting
import XCTest

final class SnapshotComparisonTests: BaseTestCase {

    private var folder = FileManager.default.temporaryDirectory

    private var reference: URL {
        folder.appending(path: "__Snapshots__/CaloriesSnapshotTests/empty-day.light.png")
    }

    private var failures: URL {
        folder.appending(path: "failures")
    }

    override func setUpWithError() throws {
        try super.setUpWithError()
        folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: folder)
        try super.tearDownWithError()
    }

    func test_comparing_failsWithTheRecordCommandAndWritesNothing_whenThereIsNoReference() throws {
        let failure = try XCTUnwrap(compare(.red, isRecording: false))

        XCTAssertTrue(failure.message.contains("CaloriesSnapshotTests/empty-day.light has no stored picture"), failure.message)
        XCTAssertTrue(failure.message.contains("scripts/snapshots.sh record CaloriesSnapshotTests"), failure.message)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), [])
    }

    func test_comparing_failsWithTheStateTheFolderAndWhatToDo_whenThePictureDiffers() throws {
        try store(.red)

        let failure = try XCTUnwrap(compare(.blue, isRecording: false))

        XCTAssertTrue(failure.message.contains("CaloriesSnapshotTests/empty-day.light differs"), failure.message)
        XCTAssertTrue(failure.message.contains(failures.path), failure.message)
        XCTAssertTrue(failure.message.contains("scripts/snapshots.sh record CaloriesSnapshotTests"), failure.message)
        XCTAssertTrue(failure.message.contains("fix the code"), failure.message)
    }

    private func compare(_ color: UIColor, isRecording: Bool) throws -> SnapshotFailure? {
        try compareWithReference(
            square(color),
            diffing: .image(precision: 1, perceptualPrecision: 0.98, scale: 1),
            reference: reference,
            isRecording: isRecording,
            failures: failures
        )
    }

    private func store(_ color: UIColor) throws {
        try FileManager.default.createDirectory(at: reference.deletingLastPathComponent(), withIntermediateDirectories: true)
        try XCTUnwrap(square(color).pngData()).write(to: reference)
    }

    private func square(_ color: UIColor) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8), format: format).image { context in
            color.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
    }
}
