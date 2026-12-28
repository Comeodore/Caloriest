import SwiftUI

struct MeasurementsSection: View {

    let uid: String
    let deletions: MeasurementsDeletionCoordinator
    @Binding var openedDay: CalendarDay?
    @Binding var openedKind: MeasurementKind?
    @Binding var isSheetOpen: Bool

    @Environment(DayClock.self) private var dayClock
    @State private var isOpen: Bool = false

    var body: some View {
        MeasurementsEditor(uid: uid, deletions: deletions, isSheetOpen: $isSheetOpen, onSave: showSaved) { records, edit in
            let hasDays = !records.allSatisfy(isDeleted)
            CollapsibleSection(title: "Measurements", isOpen: $isOpen, isCollapsible: hasDays) {
                if hasDays {
                    days(records.reversed())
                        .transition(.opacity)
                } else {
                    introduction
                        .transition(.opacity)
                }
            } accessory: {
                addButton { edit(dayClock.today) }
            }
            .animation(AppMotion.saveReveal, value: records)
        }
        .navigationDestination(item: $openedDay) { day in
            MeasurementsDayView(
                uid: uid,
                day: day,
                deletions: deletions,
                openedKind: $openedKind,
                isSheetOpen: $isSheetOpen
            )
        }
    }

    private func isDeleted(_ record: BodyMeasurements) -> Bool {
        deletions.pending[record.id] != nil
    }

    private func showSaved(_ record: BodyMeasurements) {
        guard !record.isEmpty else { return }
        withAnimation(AppMotion.saveReveal) { isOpen = true }
    }

    private func addButton(onAdd: @escaping () -> Void) -> some View {
        Button(action: onAdd) {
            Label("Add measurements", systemImage: "plus")
                .labelStyle(.iconOnly)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(AppColor.textLink)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.scalePress)
    }

    private var introduction: some View {
        GlassSurface(padding: 16) {
            Text("Follow your waist, hips, arms and more. Fill in only what you measured.")
                .font(AppFont.subhead)
                .foregroundStyle(AppColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func days(_ records: [BodyMeasurements]) -> some View {
        HistoryCard(lines: records, isDeleted: isDeleted) { shown, hasMore in
            CollapsingRows(items: shown, hasContentBelow: hasMore, isDeleted: isDeleted) { record in
                SwipeDeleteRow(
                    onDelete: { delete(record) },
                    onTap: { openedDay = record.day },
                    highlightsTap: true
                ) {
                    dayRow(record)
                }
            }
        }
    }

    private func dayRow(_ record: BodyMeasurements) -> some View {
        HStack(spacing: 10) {
            Text(record.day.rowTitle(relativeTo: dayClock.today))
                .foregroundStyle(AppColor.textPrimary)
            Spacer(minLength: 8)
            RowChevron()
        }
        .font(AppFont.subhead)
        .monospacedDigit()
        .lineLimit(1)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: ValueRow.height)
        .contentShape(Rectangle())
    }

    private func delete(_ record: BodyMeasurements) {
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) {
            deletions.scheduleDeletion(
                of: record,
                name: record.day.rowTitle(relativeTo: dayClock.today),
                repo: RepositoryFactory.measurementsRepository(),
                uid: uid
            )
        }
    }
}
