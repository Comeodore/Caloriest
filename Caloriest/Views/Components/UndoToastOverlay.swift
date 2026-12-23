import SwiftUI

struct UndoToastOverlay: View {

    let id: UUID?
    let name: String
    let onUndo: () -> Void

    var body: some View {
        ZStack {
            if let id {
                UndoToastPlate(message: message) {
                    withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse), onUndo)
                }
                .id(id)
                .transition(
                    .offset(y: 20)
                        .combined(with: .scale(scale: 0.97))
                        .combined(with: .opacity)
                )
            }
        }
        .frame(maxWidth: .infinity)
        .animation(AppMotion.standard(duration: AppMotion.Duration.undoPlateIn), value: id)
    }

    private var message: String {
        name.trimmedNonEmpty.map { String(localized: "Deleted “\($0)”") } ?? String(localized: "Deleted item")
    }
}
