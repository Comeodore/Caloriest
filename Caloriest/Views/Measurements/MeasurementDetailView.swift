import SwiftUI

struct MeasurementDetailView: View {

    let uid: String
    let kind: MeasurementKind
    let deletions: MeasurementsDeletionCoordinator
    @Binding var isSheetOpen: Bool

    @Environment(DayClock.self) private var dayClock
    @State private var range: TrendRange = .all

    var body: some View {
        MeasurementsEditor(uid: uid, deletions: deletions, isSheetOpen: $isSheetOpen) { records, edit in
            let samples = records.filter { deletions.pending[$0.id] == nil }.samples(of: kind)
            ScrollView {
                if let latest = samples.last {
                    content(samples, latest: latest, edit: edit)
                        .animation(AppMotion.saveReveal, value: samples)
                        .padding(.horizontal, 16)
                        .padding(.top, 4)
                        .padding(.bottom, 46)
                }
            }
            .dismiss(when: samples.isEmpty)
        }
        .scrollIndicators(.hidden)
        .navigationTitle(kind.title)
        .navigationBarTitleDisplayMode(.inline)
        .background(OnbBackground().ignoresSafeArea())
        .softTopEdge()
    }

    private func content(
        _ samples: [DaySample],
        latest: DaySample,
        edit: @escaping (CalendarDay) -> Void
    ) -> some View {
        let now = dayClock.today.date() ?? AppClock.now()
        let visible = range.visible(in: samples, now: now)
        return VStack(alignment: .leading, spacing: 0) {
            TrendHeader(
                latest: latest,
                first: visible.first,
                change: visible.change,
                range: range,
                unit: .centimeters,
                today: dayClock.today
            )
            if samples.count > 1 {
                TrendRangePicker(range: $range)
                    .padding(.top, 18)
                TrendChartCard(
                    plot: .make(samples: samples, visible: visible, range: range, target: nil, now: now),
                    unit: .centimeters
                )
                .padding(.top, 12)
            }
            SectionHeading("History")
                .padding(.top, 8)
            ValueHistoryList(samples: samples, unit: .centimeters, today: dayClock.today) { edit($0.day) }
        }
    }
}
