@preconcurrency import Alamofire
import Foundation

nonisolated extension Error {

    var isCancellation: Bool {
        if self is CancellationError { return true }
        guard let error = asAFError else { return (self as? URLError)?.code == .cancelled }
        return error.isExplicitlyCancelledError || (error.underlyingError as? URLError)?.code == .cancelled
    }
}
