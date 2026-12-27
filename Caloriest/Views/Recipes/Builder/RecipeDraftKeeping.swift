import SwiftUI

extension View {

    func keepsRecipeDraft(_ draft: RecipeDraftViewModel?, in keeper: RecipeDraftKeeper) -> some View {
        background {
            RecipeDraftRecorder(draft: draft, keeper: keeper)
        }
    }

    func unfinishedRecipeAlert(
        keeper: RecipeDraftKeeper,
        waiting: Binding<RecipeDraftViewModel?>,
        onOpen: @escaping (RecipeDraftViewModel) -> Void,
        onCancel: @escaping () -> Void = {}
    ) -> some View {
        modifier(UnfinishedRecipeAlert(keeper: keeper, waiting: waiting, onOpen: onOpen, onCancel: onCancel))
    }
}

private struct RecipeDraftRecorder: View {

    let draft: RecipeDraftViewModel?
    let keeper: RecipeDraftKeeper

    var body: some View {
        Color.clear
            .onChange(of: draft?.snapshot) { _, snapshot in
                guard draft != nil else { return }
                keeper.keep(snapshot)
            }
            .onChange(of: draft?.unsentPhoto) { _, photo in
                guard draft != nil else { return }
                keeper.keepPhoto(photo)
            }
            .onChange(of: draft) { closed, _ in
                guard let closed else { return }
                keeper.close(closed)
            }
            .onDisappear {
                guard let draft else { return }
                keeper.close(draft)
            }
    }
}

private struct UnfinishedRecipeAlert: ViewModifier {

    let keeper: RecipeDraftKeeper
    @Binding var waiting: RecipeDraftViewModel?
    let onOpen: (RecipeDraftViewModel) -> Void
    let onCancel: () -> Void

    func body(content: Content) -> some View {
        content.alert("Continue your recipe?", isPresented: isPresented, presenting: waiting) { requested in
            Button("Continue") {
                Task {
                    await keeper.refresh()
                    onOpen(keeper.resume() ?? requested)
                }
            }
            Button("Discard and start another", role: .destructive) {
                keeper.discard()
                onOpen(requested)
            }
            Button("Cancel", role: .cancel, action: onCancel)
        } message: { _ in
            Text(message)
        }
    }

    private var isPresented: Binding<Bool> {
        Binding(
            get: { waiting != nil },
            set: { shown in
                if !shown {
                    waiting = nil
                }
            }
        )
    }

    private var message: String {
        guard let name = keeper.unfinished?.name.trimmedNonEmpty else {
            return String(localized: "You started a recipe and did not save it.")
        }
        return String(localized: "You did not save “\(name)”.")
    }
}
