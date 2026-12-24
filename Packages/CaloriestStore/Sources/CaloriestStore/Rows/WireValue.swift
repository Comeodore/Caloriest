import Foundation

public typealias WireObject = [String: WireValue]

public nonisolated enum WireValue: Codable, Hashable, Sendable {

    case null
    case bool(Bool)
    case number(Double)
    case text(String)
    case list([WireObject])

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .text(value)
        } else {
            self = try .list(container.decode([WireObject].self))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case let .bool(value): try container.encode(value)
        case let .number(value): try container.encode(value)
        case let .text(value): try container.encode(value)
        case let .list(value): try container.encode(value)
        }
    }

    var text: String? {
        guard case let .text(value) = self else { return nil }
        return value
    }

    var list: [WireObject] {
        guard case let .list(value) = self else { return [] }
        return value
    }
}
