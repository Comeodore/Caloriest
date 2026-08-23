import SwiftUI

enum DeferredMenuAction {

    static func run(_ action: @escaping @MainActor () -> Void) {
        Task { @MainActor in
            do {
                try await Task.sleep(for: .seconds(AppMotion.Delay.menuDismissSettle))
            } catch {
                return
            }
            action()
        }
    }
}
