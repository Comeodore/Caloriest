import XCTest

final class TestLogger {

    static let shared = TestLogger()

    private init() {}

    func step(_ message: String) {
        XCTContext.runActivity(named: message) { _ in }
    }

    @discardableResult
    func step<T>(_ message: String, run: (XCTActivity) throws -> T) rethrows -> T {
        try XCTContext.runActivity(named: message) { activity in
            try run(activity)
        }
    }

    func attach(text: String, name: String) {
        let attachment = XCTAttachment(string: text)
        attachment.name = name
        attachment.lifetime = .keepAlways
        XCTContext.runActivity(named: "Attach \(name)") { activity in
            activity.add(attachment)
        }
    }

    func attach(screenshot: XCUIScreenshot, name: String) {
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        XCTContext.runActivity(named: "Attach screenshot \(name)") { activity in
            activity.add(attachment)
        }
    }
}
