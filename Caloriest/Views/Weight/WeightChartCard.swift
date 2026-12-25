import SwiftUI
import UIKit

struct WeightChartCard: View {

    struct Plot {

        private static let symbolLimit: Int = 32

        let samples: [WeightSample]
        let visible: [WeightSample]
        let axis: WeightChartAxis
        let scale: WeightChartScale
        let xDomain: ClosedRange<Date>
        let targetLineKg: Double?
        let showsSymbols: Bool

        static func make(
            samples: [WeightSample],
            visible: [WeightSample],
            range: WeightRange,
            targetKg: Double?,
            now: Date
        ) -> Plot {
            let scale = WeightChartScale.make(visibleKg: visible.map(\.kg), targetKg: targetKg)
                ?? WeightChartScale.make(visibleKg: samples.map(\.kg), targetKg: nil)
                ?? .fallback
            let xDomain = range.domain(visible: visible, now: now)
            return Plot(
                samples: samples,
                visible: visible,
                axis: WeightChartAxis(domain: xDomain),
                scale: scale,
                xDomain: xDomain,
                targetLineKg: scale.showsTargetLine ? targetKg : nil,
                showsSymbols: !visible.isEmpty && visible.count <= symbolLimit
            )
        }
    }

    static let regularHeight: CGFloat = 248
    static let compactHeight: CGFloat = 168
    static let calloutBandHeight: CGFloat = 46
    private static let emptyGlyphSide: CGFloat = 60
    private static let emptyGlyphRadius: CGFloat = 16

    let plot: Plot
    var plotHeight: CGFloat = Self.regularHeight

    @State private var rawSelection: Date?

    var body: some View {
        GlassSurface(radius: Radius.card, padding: 14, alignment: .center) {
            if plot.samples.isEmpty {
                emptyPlate
            } else {
                VStack(spacing: 0) {
                    Color.clear
                        .frame(height: Self.calloutBandHeight)
                        .overlay {
                            if let hint, selected == nil {
                                hintLabel(hint)
                            }
                        }
                    WeightTrendChart(geometry: plot.geometry, selected: selected, rawSelection: $rawSelection)
                        .frame(height: plotHeight)
                        .overlay {
                            if plot.visible.isEmpty {
                                hintLabel("No entries in this period")
                            }
                        }
                }
            }
        }
        .geometryGroup()
    }

    private var selected: WeightSample? {
        guard let rawSelection else { return nil }
        return plot.samples
            .lazy
            .filter { plot.xDomain.contains($0.date) }
            .min { abs($0.date.timeIntervalSince(rawSelection)) < abs($1.date.timeIntervalSince(rawSelection)) }
    }

    private var emptyPlate: some View {
        VStack(spacing: 4) {
            RoundedRectangle(cornerRadius: Self.emptyGlyphRadius, style: .continuous)
                .fill(AppColor.accentTint)
                .frame(width: Self.emptyGlyphSide, height: Self.emptyGlyphSide)
                .overlay(
                    Image(systemName: "figure")
                        .font(.system(size: 30, weight: .medium))
                        .foregroundStyle(AppColor.accentSystem)
                )
                .padding(.bottom, 12)
            Text("No weight logged yet")
                .font(AppFont.headline)
                .kerning(-0.43)
                .foregroundStyle(AppColor.textPrimary)
            Text("Log today's weight to start your trend.")
                .font(AppFont.secondaryNote)
                .kerning(-0.08)
                .foregroundStyle(AppColor.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 240)
        }
        .frame(maxWidth: .infinity)
        .frame(height: plotHeight + Self.calloutBandHeight)
    }

    private var hint: LocalizedStringKey? {
        guard plot.visible.count == 1 else { return nil }
        return plot.samples.count == 1
            ? "Weigh in for a few days to see a trend"
            : "Only one entry in this period"
    }

    private func hintLabel(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(AppFont.footnote)
            .foregroundStyle(AppColor.textSecondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .allowsHitTesting(false)
    }
}

private extension WeightChartCard.Plot {

    private static let axisFont = UIFont.systemFont(ofSize: 11, weight: .medium)

    var geometry: WeightChartGeometry {
        let ticks = scale.ticksKg.map { kg in
            WeightChartGeometry.Tick(
                kg: kg,
                text: DecimalText.shown(MacroFormat.decimal(kg, precision: scale.tickPrecision)),
                opacity: 1
            )
        }
        return WeightChartGeometry(
            points: samples.map { .init(id: $0.id, date: $0.date, kg: $0.kg) },
            yDomain: scale.domain,
            xDomain: xDomain,
            peakKg: samples.map(\.kg).max() ?? scale.upperKg,
            ticks: ticks,
            tickWidth: ticks.map { Self.axisFont.width(of: $0.text) }.max() ?? 0,
            dateLabels: axis.labels.map { .init(date: $0, text: dateLabel($0), opacity: 1) },
            targetKg: targetLineKg,
            targetOpacity: targetLineKg == nil ? 0 : 1,
            symbolOpacity: showsSymbols ? 1 : 0,
            latestOpacity: visible.isEmpty ? 0 : 1
        )
    }

    private func dateLabel(_ date: Date) -> String {
        switch axis.unit {
        case .day: date.formatted(.dateTime.day().month(.abbreviated))
        case .month where axis.showsYear: date.formatted(.dateTime.month(.abbreviated).year())
        case .month: date.formatted(.dateTime.month(.abbreviated))
        }
    }
}
