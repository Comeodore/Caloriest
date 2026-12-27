import SnapshotTesting
import SwiftUI
import XCTest
@testable import Caloriest

@MainActor
class SnapshotTestCase: BaseTestCase {

    private static let styles: [(name: String, style: UIUserInterfaceStyle)] = [("light", .light), ("dark", .dark)]
    private static let repository = (0..<4).reduce(URL(filePath: #filePath)) { url, _ in url.deletingLastPathComponent() }
    private static let isRecording = ProcessInfo.processInfo.environment["SNAPSHOT_RECORD"] == "1"
    private static var isAppBehindQuiet = false

    private var sceneOnScreen: UIWindowScene?

    let uid = SnapshotDiary.uid

    override class var defaultTestSuite: XCTestSuite {
        DemoMode.isActive ? super.defaultTestSuite : XCTestSuite(name: "\(self) runs only in the picture plan")
    }

    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = true
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        try ReferencePhone.check(scene)
        sceneOnScreen = scene
        try await quietTheAppBehind(on: scene)
        SnapshotDefaults.fix()
    }

    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = true
    }

    override func tearDown() async throws {
        SnapshotDefaults.release()
        sceneOnScreen = nil
        try await super.tearDown()
    }

    func seed(_ diary: SnapshotDiary) async throws {
        try await diary.write()
    }

    func expectSnapshot(
        ofScreen screen: some View,
        named name: String,
        filePath: StaticString = #filePath,
        line: UInt = #line,
        after steps: (UIWindow) async throws -> Void = { _ in }
    ) async throws {
        try await expectWindow(
            UIHostingController(rootView: inTheApp(screen)),
            scale: 1,
            named: name,
            filePath: filePath,
            line: line,
            after: steps
        )
    }

    func expectSnapshot(
        ofSheet sheet: some View,
        over screen: some View,
        named name: String,
        filePath: StaticString = #filePath,
        line: UInt = #line,
        after steps: (UIWindow) async throws -> Void = { _ in }
    ) async throws {
        let covered = screen.sheet(isPresented: .constant(true)) { sheet }
        try await expectSnapshot(ofScreen: covered, named: name, filePath: filePath, line: line, after: steps)
    }

    private func expectWindow(
        _ controller: UIViewController,
        scale: CGFloat,
        named name: String,
        filePath: StaticString,
        line: UInt,
        after steps: (UIWindow) async throws -> Void
    ) async throws {
        let window = try SnapshotWindow(controller, on: XCTUnwrap(sceneOnScreen), scale: scale)
        window.show()
        defer { window.close() }
        try await window.perform(steps)
        for (style, interfaceStyle) in Self.styles {
            do {
                let image = try await window.picture(in: interfaceStyle)
                expect(image, state: "\(name).\(style)", scale: scale, filePath: filePath, line: line)
            } catch let error as SnapshotWindow.KeepsChanging {
                XCTFail("\(name).\(style): \(error)", file: filePath, line: line)
            }
        }
    }

    private func expect(_ image: UIImage, state: String, scale: CGFloat, filePath: StaticString, line: UInt) {
        let testFile = URL(filePath: "\(filePath)")
        let testClass = testFile.deletingPathExtension().lastPathComponent
        do {
            let failure = try compareWithReference(
                image,
                diffing: .image(precision: 1, perceptualPrecision: 0.98, scale: scale),
                reference: testFile.deletingLastPathComponent().appending(path: "__Snapshots__/\(testClass)/\(state).png"),
                isRecording: Self.isRecording,
                failures: Self.repository.appending(path: "build/snapshot-failures/\(testClass)/\(state)")
            )
            guard let failure else { return }
            for file in failure.images {
                let attachment = XCTAttachment(contentsOfFile: file)
                attachment.name = "\(state) \(file.lastPathComponent)"
                add(attachment)
            }
            XCTFail(failure.message, file: filePath, line: line)
        } catch {
            XCTFail("\(state): \(error)", file: filePath, line: line)
        }
    }

    private func inTheApp(_ view: some View) -> some View {
        view
            .environment(AuthCoordinator())
            .environment(LaunchCoordinator())
            .environment(ShareImportCoordinator())
            .environment(NotificationRouter())
            .environment(DiaryDeletionCoordinator())
            .environment(DayClock())
    }

    private func quietTheAppBehind(on scene: UIWindowScene) async throws {
        guard !Self.isAppBehindQuiet else { return }
        await pollUntil(timeout: 60) { SnapshotDiary.isWrittenByTheApp }
        scene.windows.forEach { $0.rootViewController = UIViewController() }
        DemoMode.startOver()
        Self.isAppBehindQuiet = true
    }
}
