import SwiftUI

extension View {

    func unsentChangesAlert(isPresented: Binding<Bool>, signOutAnyway: @escaping () -> Void) -> some View {
        alert("Some changes aren't saved online yet", isPresented: isPresented) {
            Button("Stay signed in", role: .cancel) {}
            Button("Sign out anyway", role: .destructive, action: signOutAnyway)
        } message: {
            Text("If you sign out now, they will be lost. To keep them, connect to the internet and wait a moment.")
        }
    }
}
