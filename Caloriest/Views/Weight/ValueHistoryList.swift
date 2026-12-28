import SwiftUI

struct ValueHistoryList: View {

    private struct Line: Identifiable {
        let sample: DaySample
        let change: Double?

        var id: String {
            sample.id
        }
    }

    let samples: [DaySample]
    let unit: MeasureUnit
    let today: CalendarDay
    let onEdit: (DaySample) -> Void

    var body: some View {
        HistoryCard(lines: lines) { shown, hasMore in
            ForEach(shown) { line in
                row(line)
                    .hairlineBelow(line.id != shown.last?.id || hasMore)
            }
        }
    }

    private var lines: [Line] {
        let recent = samples.suffix(HistoryLength.expanded + 1)
        return zip(recent.dropFirst(), recent).map { Line(sample: $0, change: $0.value - $1.value) }.reversed()
            + (samples.count <= HistoryLength.expanded ? samples.prefix(1).map { Line(sample: $0, change: nil) } : [])
    }

    private func row(_ line: Line) -> some View {
        Button {
            onEdit(line.sample)
        } label: {
            ValueRow(
                title: line.sample.day.rowTitle(relativeTo: today),
                change: line.change,
                value: unit.text(line.sample.value)
            )
        }
        .buttonStyle(.rowHighlight)
    }
}
