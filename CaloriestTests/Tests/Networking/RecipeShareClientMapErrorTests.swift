@preconcurrency import Alamofire
import XCTest
@testable import Caloriest

@MainActor
final class RecipeShareClientMapErrorTests: BaseTestCase {

    func test_mapError_status404_returnsNotFound_expectedFromSpec() {
        let error = URLError(.badServerResponse)
        let result = RecipeShareClient.mapError(error, status: 404)
        XCTAssertEqual(
            result,
            .notFound,
            "Spec §7.8 v2.1 proxy contract: HTTP 404 on fetch → RecipeShareNetworkError.notFound. " +
                "Mutant: 404 not handled → falls through to .malformed, coordinator maps as corrupt payload."
        )
    }

    func test_mapError_status410_returnsExpired_expectedFromSpec() {
        let error = URLError(.badServerResponse)
        let result = RecipeShareClient.mapError(error, status: 410)
        XCTAssertEqual(
            result,
            .expired,
            "Spec §7.8 v2.1: HTTP 410 Gone → .expired (server-side expiry). " +
                "Mutant: 410 maps to .notFound → coordinator cannot distinguish expired from missing."
        )
    }

    func test_mapError_status401_returnsUnauthorized_expectedFromSpec() {
        let error = URLError(.badServerResponse)
        let result = RecipeShareClient.mapError(error, status: 401)
        XCTAssertEqual(
            result,
            .unauthorized,
            "Spec §7.8 v2.1: HTTP 401 Unauthorized → .unauthorized (expired bearer token). " +
                "Mutant: 401 maps to .server → repo maps as .malformed, auth problem never surfaced."
        )
    }

    func test_mapError_status403_returnsUnauthorized_expectedFromSpec() {
        let error = URLError(.badServerResponse)
        let result = RecipeShareClient.mapError(error, status: 403)
        XCTAssertEqual(
            result,
            .unauthorized,
            "Spec §7.8 v2.1: HTTP 403 Forbidden (same bucket as 401) → .unauthorized. " +
                "Mutant: 403 maps to .server → authorization failure appears as a generic server error."
        )
    }

    func test_mapError_status500_returnsServer_expectedFromSpec() {
        let error = URLError(.badServerResponse)
        let result = RecipeShareClient.mapError(error, status: 500)
        XCTAssertEqual(
            result,
            .server,
            "Spec §7.8 v2.1: HTTP 500 → .server (5xx range). " +
                "Mutant: 500 falls to .malformed → user sees corrupt-payload message for a server outage."
        )
    }

    func test_mapError_status503_returnsServer_expectedFromSpec() {
        let error = URLError(.badServerResponse)
        let result = RecipeShareClient.mapError(error, status: 503)
        XCTAssertEqual(
            result,
            .server,
            "Spec §7.8 v2.1: HTTP 503 (within 500...599) → .server. " +
                "Mutant: 503 not in range (off-by-one on upper bound) → falls to .malformed."
        )
    }

    func test_mapError_urlErrorNotConnectedToInternet_returnsOffline_expectedFromSpec() {
        let urlError = URLError(.notConnectedToInternet)
        let afError = AFError.sessionTaskFailed(error: urlError)
        let result = RecipeShareClient.mapError(afError, status: nil)
        XCTAssertEqual(
            result,
            .offline,
            "Spec §7.8 v2.1: URLError.notConnectedToInternet (wrapped in AFError.sessionTaskFailed) → .offline. " +
                "Mutant: offline URLError codes not checked → mapped as .malformed, retry never offered."
        )
    }

    func test_mapError_urlErrorTimedOut_returnsOffline_expectedFromSpec() {
        let urlError = URLError(.timedOut)
        let afError = AFError.sessionTaskFailed(error: urlError)
        let result = RecipeShareClient.mapError(afError, status: nil)
        XCTAssertEqual(
            result,
            .offline,
            "Spec §7.8 v2.1: URLError.timedOut (wrapped in sessionTaskFailed) → .offline. " +
                "Mutant: timedOut not in offlineCodes set → falls to .malformed."
        )
    }

    func test_mapError_urlErrorNetworkConnectionLost_returnsOffline_expectedFromSpec() {
        let urlError = URLError(.networkConnectionLost)
        let afError = AFError.sessionTaskFailed(error: urlError)
        let result = RecipeShareClient.mapError(afError, status: nil)
        XCTAssertEqual(
            result,
            .offline,
            "Spec §7.8 v2.1: URLError.networkConnectionLost → .offline. " +
                "Mutant: code not in offlineCodes → .malformed."
        )
    }

    func test_mapError_responseSerializationFailed_returnsMalformed_expectedFromSpec() {
        let afError = AFError.responseSerializationFailed(reason: .inputDataNilOrZeroLength)
        let result = RecipeShareClient.mapError(afError, status: nil)
        XCTAssertEqual(
            result,
            .malformed,
            "Spec §7.8 v2.1: deserialization failure (e.g. server returned non-JSON) → .malformed. " +
                "Mutant: responseSerializationFailed branch absent → falls to generic .malformed (same result, " +
                "but explicit coverage confirms the intended path is reachable)."
        )
    }

    func test_mapError_afErrorUnacceptableStatus404_returnsNotFound_expectedFromSpec() {
        let afError = AFError.responseValidationFailed(
            reason: .unacceptableStatusCode(code: 404)
        )
        let result = RecipeShareClient.mapError(afError, status: nil)
        XCTAssertEqual(
            result,
            .notFound,
            "Spec §7.8 v2.1: when no HTTP response is available (status nil) but AFError carries " +
                "unacceptableStatusCode(404) → .notFound. " +
                "Hand-derived: mapError checks AFError branches when status nil. " +
                "Mutant: AFError branch for unacceptableStatusCode absent → .malformed returned."
        )
    }

    func test_mapError_afErrorUnacceptableStatus410_returnsExpired_expectedFromSpec() {
        let afError = AFError.responseValidationFailed(
            reason: .unacceptableStatusCode(code: 410)
        )
        let result = RecipeShareClient.mapError(afError, status: nil)
        XCTAssertEqual(
            result,
            .expired,
            "Spec §7.8 v2.1: AFError.unacceptableStatusCode(410) → .expired when status nil. " +
                "Mutant: 410 in AFError branch maps to .notFound → cannot distinguish expiry from missing."
        )
    }
}
