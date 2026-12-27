import SnapshotTesting
import UIKit

struct SnapshotFailure {
    let message: String
    var images: [URL] = []
}

func compareWithReference(
    _ image: UIImage,
    diffing: Diffing<UIImage>,
    reference: URL,
    isRecording: Bool,
    failures: URL
) throws -> SnapshotFailure? {
    let files = FileManager.default
    if files.fileExists(atPath: failures.path) {
        try files.removeItem(at: failures)
    }

    let testClass = reference.deletingLastPathComponent().lastPathComponent
    let state = "\(testClass)/\(reference.deletingPathExtension().lastPathComponent)"
    let recordCommand = "scripts/snapshots.sh record \(testClass)"
    let stored = files.contents(atPath: reference.path)
    let mismatch = stored.flatMap { diffing.diffV2(diffing.fromData($0), image) }

    if stored != nil, mismatch == nil {
        return nil
    }
    if isRecording {
        try files.createDirectory(at: reference.deletingLastPathComponent(), withIntermediateDirectories: true)
        try diffing.toData(image).write(to: reference, options: .atomic)
        return SnapshotFailure(message: "Recorded \(stored == nil ? "new" : "changed") picture \(reference.path)")
    }
    guard let (difference, attachments) = mismatch else {
        return SnapshotFailure(
            message: "\(state) has no stored picture, and none was recorded. "
                + "Record it with `\(recordCommand)`, look at the PNG, then run the check again."
        )
    }

    try files.createDirectory(at: failures, withIntermediateDirectories: true)
    var images: [URL] = []
    for case let .data(png, name) in attachments {
        let file = failures.appending(path: name)
        try png.write(to: file)
        images.append(file)
    }
    return SnapshotFailure(
        message: [
            "\(state) differs from its stored picture. \(difference)",
            "Look at reference.png, failure.png and difference.png in \(failures.path)/",
            "Intended change: re-record with `\(recordCommand)` and check that `git status` lists only the states you meant to change.",
            "Not intended: fix the code, never re-record just to pass."
        ].joined(separator: "\n"),
        images: images
    )
}
