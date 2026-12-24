import Foundation
import GRDB

public nonisolated struct Instant: Codable, Hashable, Comparable, Sendable {

    private static let wholeSeconds = Date.ISO8601FormatStyle()
    private static let withFraction = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    public let milliseconds: Int64

    public init(milliseconds: Int64) {
        self.milliseconds = milliseconds
    }

    public init(_ date: Date) {
        self.init(milliseconds: Int64((date.timeIntervalSince1970 * 1000).rounded()))
    }

    init?(wire: String) {
        guard let date = (try? Self.withFraction.parse(wire)) ?? (try? Self.wholeSeconds.parse(wire)) else { return nil }
        self.init(date)
    }

    public var date: Date {
        Date(timeIntervalSince1970: Double(milliseconds) / 1000)
    }

    var wire: String {
        let (seconds, rest) = milliseconds.quotientAndRemainder(dividingBy: 1000)
        let fraction = String(1000 + rest).dropFirst()
        return Date(timeIntervalSince1970: Double(seconds)).formatted(Self.wholeSeconds).dropLast() + ".\(fraction)Z"
    }

    public static func < (lhs: Instant, rhs: Instant) -> Bool {
        lhs.milliseconds < rhs.milliseconds
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        guard let instant = try Instant(wire: container.decode(String.self)) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not a time")
        }
        self = instant
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(wire)
    }
}

nonisolated extension Instant: DatabaseValueConvertible {

    public var databaseValue: DatabaseValue {
        milliseconds.databaseValue
    }

    public static func fromDatabaseValue(_ value: DatabaseValue) -> Instant? {
        Int64.fromDatabaseValue(value).map(Instant.init(milliseconds:))
    }
}
