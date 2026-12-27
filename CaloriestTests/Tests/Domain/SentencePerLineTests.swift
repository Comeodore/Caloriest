import UIKit
import XCTest
@testable import Caloriest

final class SentencePerLineTests: BaseTestCase {

    func test_everySentenceOfASearchError_fitsTheCardOfAnIPhone12() {
        let errors: [ProxyError] = [
            .offline, .slow, .unreachable, .sourcesUnavailable, .signInAgain, .rateLimited(retryAfter: 3540), .malformed
        ]
        for line in errors.flatMap({ $0.message.sentencePerLine.components(separatedBy: "\n") }) {
            XCTAssertLessThanOrEqual(UIFont.systemFont(ofSize: 13.5).width(of: line, kerning: -0.08), 255, line)
        }
    }
}
