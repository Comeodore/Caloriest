import SwiftUI

struct MeasurementsDayView: View {

    let uid: String
    let day: CalendarDay
    let deletions: MeasurementsDeletionCoordinator
    @Binding var openedKind: MeasurementKind?
    @Binding var isSheetOpen: Bool

    @Environment(DayClock.self) private var dayClock

    var body: some View {
        MeasurementsEditor(uid: uid, deletions: deletions, isSheetOpen: $isSheetOpen) { stored, edit in
            let records = stored.filter { deletions.pending[$0.id] == nil }
            let record = records.first { $0.day == day }
            ScrollView {
                if let record {
                    content(record, among: records)
                        .animation(AppMotion.saveReveal, value: records)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 46)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Edit") { edit(day) }
                }
            }
            .dismiss(when: record == nil)
        }
        .scrollIndicators(.hidden)
        .navigationTitle(day.titleWithDate(relativeTo: dayClock.today))
        .navigationBarTitleDisplayMode(.inline)
        .background(OnbBackground().ignoresSafeArea())
        .softTopEdge()
        .navigationDestination(item: $openedKind) { kind in
            MeasurementDetailView(uid: uid, kind: kind, deletions: deletions, isSheetOpen: $isSheetOpen)
        }
    }

    private func content(_ record: BodyMeasurements, among records: [BodyMeasurements]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(MeasurementKind.Region.allCases, id: \.self) { region in
                let measured = region.parts.flatMap(\.kinds).filter { record[$0] != nil }
                if !measured.isEmpty {
                    SectionHeading(title: region.title)
                    GlassSurface {
                        ForEach(measured) { kind in
                            if let value = record[kind] {
                                row(kind, value: value, change: records.change(of: kind, on: day))
                                    .hairlineBelow(kind != measured.last)
                            }
                        }
                    }
                }
            }
        }
    }

    private func row(_ kind: MeasurementKind, value: Double, change: Double?) -> some View {
        Button {
            openedKind = kind
        } label: {
            ValueRow(title: kind.title, change: change, value: Quantity.centimeters(value), opensPage: true)
        }
        .buttonStyle(.rowHighlight)
    }
}
