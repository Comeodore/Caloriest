import SwiftUI

struct WeightHistoryList: View {

    private struct Line: Identifiable {
        let sample: WeightSample
        let deltaKg: Double?

        var id: String {
            sample.id
        }
    }

    private static let collapsedCount: Int = 5
    private static let expandedCount: Int = 60
    private static let rowHeight: CGFloat = 52

    let samples: [WeightSample]
    let today: CalendarDay
    let onEdit: (WeightSample) -> Void

    @State private var expanded: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeading("History")
            GlassSurface {
                ForEach(shown) { line in
                    row(line)
                        .hairlineBelow(line.id != shown.last?.id || canExpand)
                }
                if canExpand {
                    expandRow
                }
            }
        }
    }

    private var lines: [Line] {
        let recent = samples.suffix(Self.expandedCount + 1)
        return zip(recent.dropFirst(), recent).map { Line(sample: $0, deltaKg: $0.kg - $1.kg) }.reversed()
            + (samples.count <= Self.expandedCount ? samples.prefix(1).map { Line(sample: $0, deltaKg: nil) } : [])
    }

    private var shown: [Line] {
        Array(lines.prefix(expanded ? Self.expandedCount : Self.collapsedCount))
    }

    private var canExpand: Bool {
        !expanded && lines.count > Self.collapsedCount
    }

    private func row(_ line: Line) -> some View {
        Button {
            onEdit(line.sample)
        } label: {
            HStack(spacing: 10) {
                Text(dayTitle(line.sample.day))
                    .font(AppFont.subhead)
                    .foregroundStyle(AppColor.textPrimary)
                Spacer(minLength: 8)
                if let delta = deltaText(line.deltaKg) {
                    Text(delta)
                        .font(AppFont.footnote)
                        .foregroundStyle(AppColor.textSecondary)
                }
                Text(Quantity.kilograms(line.sample.kg))
                    .font(AppFont.kcalRowValue)
                    .foregroundStyle(AppColor.textPrimary)
                    .frame(minWidth: 76, alignment: .trailing)
            }
            .monospacedDigit()
            .lineLimit(1)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: Self.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.rowHighlight)
    }

    private var expandRow: some View {
        Button {
            withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) { expanded = true }
        } label: {
            Text("Show more")
                .font(AppFont.subhead)
                .foregroundStyle(AppColor.textLink)
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: Self.rowHeight, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.rowHighlight)
    }

    private func dayTitle(_ day: CalendarDay) -> String {
        day.title(relativeTo: today, format: day.year == today.year ? "EEE, d MMM" : "d MMM yyyy")
    }

    private func deltaText(_ delta: Double?) -> String? {
        guard let delta, Quantity.number(abs(delta)) != Quantity.number(0) else { return nil }
        return (delta > 0 ? "+" : "−") + Quantity.number(abs(delta))
    }
}
