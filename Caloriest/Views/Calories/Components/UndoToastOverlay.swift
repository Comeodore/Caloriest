import SwiftUI

struct UndoToastOverlay: View {

    @Environment(DiaryDeletionCoordinator.self) private var coordinator

    var body: some View {
        ZStack {
            if let pending = coordinator.visibleToast {
                UndoToastPlate(message: toastText(for: pending)) {
                    withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) {
                        coordinator.undo(entryId: pending.entryId)
                    }
                }
                .id(pending.id)
                .transition(
                    .offset(y: 20)
                        .combined(with: .scale(scale: 0.97))
                        .combined(with: .opacity)
                )
                .accessibilityElement(children: .contain)
            }
        }
        .frame(maxWidth: .infinity)
        .animation(
            AppMotion.standard(duration: AppMotion.Duration.undoPlateIn),
            value: coordinator.visibleToast?.id
        )
    }

    private func toastText(for pending: DiaryDeletionCoordinator.Pending) -> String {
        let name = pending.foodName.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty {
            return "Removed item"
        }
        return "Removed «\(name)»"
    }
}
