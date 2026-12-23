import UIKit
import XCTest
@testable import Caloriest

final class SentencePerLineTests: BaseTestCase {

    func test_everySentence_startsItsOwnLine() {
        XCTAssertEqual(
            "You're offline. Your own products still work.".sentencePerLine,
            "You're offline.\nYour own products still work."
        )
    }

    func test_oneSentence_andANumberWithAPoint_stayOnOneLine() {
        XCTAssertEqual("Some products may be missing.".sentencePerLine, "Some products may be missing.")
        XCTAssertEqual("Enter 1.5 g or more.".sentencePerLine, "Enter 1.5 g or more.")
    }

    func test_everySentenceOfASearchError_fitsTheCardOfAnIPhone12() {
        let errors: [ProxyError] = [
            .offline, .slow, .unreachable, .sourcesUnavailable, .signInAgain, .rateLimited(retryAfter: 3540), .malformed
        ]
        for line in errors.flatMap({ $0.message.sentencePerLine.components(separatedBy: "\n") }) {
            XCTAssertLessThanOrEqual(UIFont.systemFont(ofSize: 13.5).width(of: line, kerning: -0.08), 255, line)
        }
    }
}
