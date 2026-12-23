import SwiftUI

extension View {

    func focusAfterPush(_ focus: @escaping () -> Void) -> some View {
        modifier(FocusAfterPush(focus: focus))
    }
}

private struct FocusAfterPush: ViewModifier {

    let focus: () -> Void

    @State private var isDone = false

    func body(content: Content) -> some View {
        content.task {
            guard !isDone, (try? await Task.sleep(for: .seconds(AppMotion.Duration.pushSettle))) != nil else { return }
            isDone = true
            focus()
        }
    }
}
