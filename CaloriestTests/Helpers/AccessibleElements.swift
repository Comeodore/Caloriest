import UIKit
import XCTest

extension BaseTestCase {

    func tapButton(_ label: String, in window: UIWindow) async throws {
        try await withElement(label, .button, in: window) { button in
            XCTAssertTrue(button.accessibilityActivate(), "\(label) did not take the tap")
        }
    }

    func see(_ text: String, in window: UIWindow) async throws {
        try await withElement(text, .staticText, in: window) { _ in }
    }

    private func withElement(
        _ label: String,
        _ traits: UIAccessibilityTraits,
        in window: UIWindow,
        _ act: (NSObject) -> Void
    ) async throws {
        try Accessibility.turn(on: true)
        defer { try? Accessibility.turn(on: false) }
        await pollUntil(timeout: 10) { Self.element(label, traits, in: window) != nil }
        try act(XCTUnwrap(Self.element(label, traits, in: window), "Not on the screen: \(label)"))
    }

    private static func element(_ label: String, _ traits: UIAccessibilityTraits, in object: NSObject) -> NSObject? {
        if object.accessibilityLabel == label, object.accessibilityTraits.contains(traits) { return object }
        let elements = object.accessibilityElements?.compactMap { $0 as? NSObject } ?? []
        let views = (object as? UIView)?.subviews ?? []
        return (elements + views).lazy.compactMap { element(label, traits, in: $0) }.first
    }
}

// SwiftUI describes its elements only while accessibility is on, and no public call turns it on inside a test.
private enum Accessibility {

    static func turn(on isOn: Bool) throws {
        let library = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW)
        let set = try XCTUnwrap(dlsym(library, "_AXSSetAutomationEnabled"))
        unsafeBitCast(set, to: (@convention(c) (Int32) -> Void).self)(isOn ? 1 : 0)
    }
}
