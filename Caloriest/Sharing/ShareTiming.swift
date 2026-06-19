import Foundation

nonisolated func shareTimingMs(_ duration: Duration) -> Int {
    let components = duration.components
    let seconds = Double(components.seconds)
    let attoseconds = Double(components.attoseconds)
    return Int(((seconds * 1000) + (attoseconds / 1e15)).rounded())
}
