import UIKit
import XCTest

extension SnapshotTestCase {

    func tapButton(_ label: String, in window: UIWindow) async throws {
        try Accessibility.turn(on: true)
        defer { try? Accessibility.turn(on: false) }
        await pollUntil(timeout: 10) { Self.button(label, in: window) != nil }
        let button = try XCTUnwrap(Self.button(label, in: window), "No button \(label)")
        XCTAssertTrue(button.accessibilityActivate(), "\(label) did not take the tap")
    }

    private static func button(_ label: String, in object: NSObject) -> NSObject? {
        if object.accessibilityLabel == label, object.accessibilityTraits.contains(.button) { return object }
        let elements = object.accessibilityElements?.compactMap { $0 as? NSObject } ?? []
        let views = (object as? UIView)?.subviews ?? []
        return (elements + views).lazy.compactMap { button(label, in: $0) }.first
    }
}

// SwiftUI describes its buttons only while accessibility is on, and no public call turns it on inside a test.
private enum Accessibility {

    static func turn(on isOn: Bool) throws {
        let library = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW)
        let set = try XCTUnwrap(dlsym(library, "_AXSSetAutomationEnabled"))
        unsafeBitCast(set, to: (@convention(c) (Int32) -> Void).self)(isOn ? 1 : 0)
    }
}
