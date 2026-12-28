import SwiftUI

struct MeasurementsEditor<Content: View>: View {

    let uid: String
    let deletions: MeasurementsDeletionCoordinator
    @Binding var isSheetOpen: Bool
    var onSave: (BodyMeasurements) -> Void = { _ in }
    @ViewBuilder let content: (_ records: [BodyMeasurements], _ edit: @escaping (CalendarDay) -> Void) -> Content

    @Environment(DayClock.self) private var dayClock
    @Stored(.measurements) private var records: [BodyMeasurements]
    @State private var edited: Presented<MeasurementsViewModel>?

    var body: some View {
        content(records, edit)
            .sheetAfterPrevious(item: $edited) { edited in
                MeasurementsSheet(uid: uid, viewModel: edited.value, onSave: onSave)
                    .presentationDetents([.large])
                    .onAppear { isSheetOpen = true }
                    .onDisappear { isSheetOpen = false }
            }
    }

    private func edit(_ day: CalendarDay) {
        edited = Presented(
            MeasurementsViewModel(
                day: day,
                dayClock: dayClock,
                records: records.filter { deletions.pending[$0.id] == nil },
                deletions: deletions
            )
        )
    }
}
