import Foundation

nonisolated struct BodyMeasurements: Identifiable, Equatable {

    let day: CalendarDay
    private(set) var values: [MeasurementKind: Double]

    init(day: CalendarDay, values: [MeasurementKind: Double] = [:]) {
        self.day = day
        self.values = values
    }

    var id: String {
        day.iso
    }

    var isEmpty: Bool {
        values.isEmpty
    }

    var isWithinLimits: Bool {
        values.values.allSatisfy(NumericLimit.girth.range.contains)
    }

    subscript(kind: MeasurementKind) -> Double? {
        get { values[kind] }
        set { values[kind] = newValue }
    }
}

nonisolated extension [BodyMeasurements] {

    func samples(of kind: MeasurementKind) -> [DaySample] {
        compactMap { record in
            record[kind].flatMap { DaySample(day: record.day, value: $0) }
        }
    }

    func change(of kind: MeasurementKind, on day: CalendarDay) -> Double? {
        let samples = samples(of: kind)
        return samples.firstIndex { $0.day == day }.flatMap { samples[...$0].suffix(2).change }
    }
}
