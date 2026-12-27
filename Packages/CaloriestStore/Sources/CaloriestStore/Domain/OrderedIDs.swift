import Foundation

nonisolated struct OrderedIDs {

    private let milliseconds: UInt64
    private var sequence: UInt16 = 0

    init(at now: Instant) {
        milliseconds = UInt64(max(0, now.milliseconds))
    }

    mutating func next() -> UUID {
        var bytes = UUID().uuid
        bytes.0 = UInt8(truncatingIfNeeded: milliseconds >> 40)
        bytes.1 = UInt8(truncatingIfNeeded: milliseconds >> 32)
        bytes.2 = UInt8(truncatingIfNeeded: milliseconds >> 24)
        bytes.3 = UInt8(truncatingIfNeeded: milliseconds >> 16)
        bytes.4 = UInt8(truncatingIfNeeded: milliseconds >> 8)
        bytes.5 = UInt8(truncatingIfNeeded: milliseconds)
        bytes.6 = 0x70 | UInt8(truncatingIfNeeded: sequence >> 8) & 0x0F
        bytes.7 = UInt8(truncatingIfNeeded: sequence)
        sequence += 1
        return UUID(uuid: bytes)
    }
}
