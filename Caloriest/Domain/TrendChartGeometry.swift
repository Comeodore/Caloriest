import Foundation

nonisolated struct TrendChartGeometry: Equatable {

    struct Point: Equatable, Identifiable {
        let id: String
        var date: Date
        var value: Double
    }

    struct Tick: Equatable, Identifiable {
        var value: Double
        let text: String
        var opacity: Double

        var id: String {
            text
        }
    }

    struct DateLabel: Equatable, Identifiable {
        let date: Date
        let text: String
        var opacity: Double

        var id: String {
            "\(text) \(date.timeIntervalSinceReferenceDate)"
        }
    }

    private static let growthOffset: TimeInterval = 60
    private static let neighbours: Int = 2
    private static let edgeFade: Double = 0.15
    private static let labelFade: Double = 0.35

    var points: [Point]
    var yDomain: ClosedRange<Double>
    var xDomain: ClosedRange<Date>
    var peak: Double
    var ticks: [Tick]
    var tickWidth: Double
    var dateLabels: [DateLabel]
    var target: Double?
    var targetOpacity: Double
    var symbolOpacity: Double
    var latestOpacity: Double

    var shownTicks: [Tick] {
        let reach = (yDomain.upperBound - yDomain.lowerBound) * Self.edgeFade
        return ticks.compactMap { tick in
            var shown = tick
            shown.value = min(max(tick.value, yDomain.lowerBound), yDomain.upperBound)
            shown.opacity *= max(0, 1 - abs(tick.value - shown.value) / reach)
            return shown.opacity > 0 ? shown : nil
        }
    }

    var shownDateLabels: [DateLabel] {
        dateLabels.filter { xDomain.contains($0.date) && $0.opacity > 0 }
    }

    func start(towards end: TrendChartGeometry) -> TrendChartGeometry {
        guard !points.isEmpty else { return end }
        var start = self
        let known = Dictionary(points.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var previous: Point?
        start.points = end.points.map { point in
            let held = known[point.id] ?? Self.bud(of: point, after: previous, in: points)
            previous = held
            return held
        }
        start.ticks = Self.joined(ticks, with: end.ticks, opacity: \.opacity)
        start.dateLabels = Self.joined(dateLabels, with: end.dateLabels, opacity: \.opacity)
        start.target = targetOpacity > 0 ? target : end.target
        return start
    }

    func end(from start: TrendChartGeometry) -> TrendChartGeometry {
        var end = self
        end.ticks = Self.matched(ticks, to: start.ticks, opacity: \.opacity)
        end.dateLabels = Self.matched(dateLabels, to: start.dateLabels, opacity: \.opacity)
        end.target = target ?? start.target
        return end
    }

    func moved(towards end: TrendChartGeometry, by fraction: Double) -> TrendChartGeometry {
        guard fraction < 1, points.count == end.points.count else { return end }
        func mix(_ from: Double, _ to: Double) -> Double {
            from + (to - from) * fraction
        }
        func mix(_ from: Date, _ to: Date) -> Date {
            from.addingTimeInterval(to.timeIntervalSince(from) * fraction)
        }
        func fade(_ from: Double, _ to: Double) -> Double {
            let start = to > from ? 1 - Self.labelFade : 0
            return from + (to - from) * min(max((fraction - start) / Self.labelFade, 0), 1)
        }
        var moved = end
        moved.points = zip(points, end.points).map { from, to in
            Point(id: to.id, date: mix(from.date, to.date), value: mix(from.value, to.value))
        }
        moved.yDomain = mix(yDomain.lowerBound, end.yDomain.lowerBound)...mix(yDomain.upperBound, end.yDomain.upperBound)
        moved.xDomain = mix(xDomain.lowerBound, end.xDomain.lowerBound)...mix(xDomain.upperBound, end.xDomain.upperBound)
        moved.peak = mix(peak, end.peak)
        moved.tickWidth = mix(tickWidth, end.tickWidth)
        for index in moved.ticks.indices {
            moved.ticks[index].opacity = fade(ticks[index].opacity, end.ticks[index].opacity)
        }
        for index in moved.dateLabels.indices {
            moved.dateLabels[index].opacity = fade(dateLabels[index].opacity, end.dateLabels[index].opacity)
        }
        if let from = target, let to = end.target {
            moved.target = mix(from, to)
        }
        moved.targetOpacity = mix(targetOpacity, end.targetOpacity)
        moved.symbolOpacity = mix(symbolOpacity, end.symbolOpacity)
        moved.latestOpacity = mix(latestOpacity, end.latestOpacity)
        return moved
    }

    func trimmed(to dates: ClosedRange<Date>) -> TrendChartGeometry {
        guard let first = points.firstIndex(where: { $0.date >= dates.lowerBound }) else {
            var trimmed = self
            trimmed.points = Array(points.suffix(Self.neighbours))
            return trimmed
        }
        let last = points.lastIndex { $0.date <= dates.upperBound } ?? first
        let lower = max(points.startIndex, first - Self.neighbours)
        let upper = min(points.endIndex - 1, max(first, last) + Self.neighbours)
        var trimmed = self
        trimmed.points = Array(points[lower...upper])
        return trimmed
    }

    private static func bud(of point: Point, after previous: Point?, in points: [Point]) -> Point {
        if let previous {
            return Point(id: point.id, date: previous.date.addingTimeInterval(growthOffset), value: previous.value)
        }
        guard let next = points.first else { return point }
        return Point(id: point.id, date: next.date.addingTimeInterval(-growthOffset), value: next.value)
    }

    private static func joined<Mark: Identifiable>(
        _ shown: [Mark],
        with coming: [Mark],
        opacity: WritableKeyPath<Mark, Double>
    ) -> [Mark] {
        let held = shown.filter { $0[keyPath: opacity] > 0 }
        let ids = Set(held.map(\.id))
        return held + coming.filter { !ids.contains($0.id) }.map { mark in
            var hidden = mark
            hidden[keyPath: opacity] = 0
            return hidden
        }
    }

    private static func matched<Mark: Identifiable>(
        _ coming: [Mark],
        to joined: [Mark],
        opacity: WritableKeyPath<Mark, Double>
    ) -> [Mark] {
        let ids = Set(coming.map(\.id))
        return joined.map { mark in
            var settled = mark
            settled[keyPath: opacity] = ids.contains(mark.id) ? 1 : 0
            return settled
        }
    }
}
