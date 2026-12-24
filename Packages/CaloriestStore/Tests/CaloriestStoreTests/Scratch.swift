import Foundation
import XCTest

enum Scratch {

    struct RefusedDelete: Error, Equatable {
        let path: String
    }

    static let root: URL = {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("caloriest-tests-\(UUID().uuidString)")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        } catch {
            fatalError("no temporary folder: \(error)")
        }
        atexit { rmdir(Scratch.root.path) }
        return folder
    }()

    static func newFolder() -> URL {
        root.appendingPathComponent(UUID().uuidString)
    }

    static func remove(_ url: URL) throws {
        try check(url)
        guard (try? FileManager.default.attributesOfItem(atPath: url.path)) != nil else { return }
        try FileManager.default.removeItem(at: url)
    }

    static func check(_ url: URL) throws {
        let refusal = RefusedDelete(path: url.path)
        guard url.isFileURL, url.path.hasPrefix("/"), !url.pathComponents.contains(".."),
              let root = realPath(root), let parent = realPath(url.deletingLastPathComponent()) else { throw refusal }
        let name = url.lastPathComponent
        guard !name.isEmpty, name != "/", name != ".", (parent + "/").hasPrefix(root + "/") else { throw refusal }
    }

    private static func realPath(_ url: URL) -> String? {
        guard let path = realpath(url.path, nil) else { return nil }
        defer { free(path) }
        return String(cString: path)
    }
}

final class ScratchTests: XCTestCase {

    func testOnlyWhatIsInsideTheFreshFolderCanBeDeleted() throws {
        let files = FileManager.default
        let folder = Scratch.newFolder()
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        let wayOut = folder.appendingPathComponent("way-out")
        try files.createSymbolicLink(at: wayOut, withDestinationURL: files.homeDirectoryForCurrentUser)

        let forbidden = [
            URL(fileURLWithPath: "/"),
            URL(fileURLWithPath: ""),
            URL(fileURLWithPath: "/Applications"),
            files.homeDirectoryForCurrentUser,
            files.homeDirectoryForCurrentUser.appendingPathComponent("Documents"),
            files.temporaryDirectory,
            files.temporaryDirectory.appendingPathComponent("something-else"),
            URL(fileURLWithPath: files.currentDirectoryPath),
            Scratch.root,
            Scratch.root.appendingPathExtension("old"),
            URL(string: "file://\(Scratch.root.path)/../x") ?? Scratch.root,
            URL(string: "file://\(folder.path)/..") ?? Scratch.root,
            wayOut.appendingPathComponent("Documents"),
            Scratch.root.appendingPathComponent("no-such-parent/x")
        ]
        for url in forbidden {
            XCTAssertThrowsError(try Scratch.check(url), url.path) { XCTAssertTrue($0 is Scratch.RefusedDelete) }
        }

        try Scratch.remove(wayOut)
        XCTAssertTrue(files.fileExists(atPath: files.homeDirectoryForCurrentUser.path), "only the link goes, not its target")
        try Scratch.remove(folder)
        XCTAssertFalse(files.fileExists(atPath: folder.path))
        try Scratch.remove(folder)
    }

    func testNoTestDeletesAFileWithoutTheHelper() throws {
        let here = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        let sources = here.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Sources")
        let helper = URL(fileURLWithPath: #filePath).lastPathComponent
        for folder in [here, sources] {
            for case let file as URL in FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil) ?? .init()
                where file.pathExtension == "swift" && file.lastPathComponent != helper {
                let text = try String(contentsOf: file, encoding: .utf8)
                for call in ["removeItem", "trashItem", "unlink(", "rmdir(", "removefile", "replaceItem"] {
                    XCTAssertFalse(text.contains(call), "\(file.lastPathComponent) calls \(call)")
                }
            }
        }
    }
}
