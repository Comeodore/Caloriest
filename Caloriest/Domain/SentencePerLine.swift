import Foundation

nonisolated extension String {

    var sentencePerLine: String {
        replacingOccurrences(of: ". ", with: ".\n")
    }
}
