import SwiftUI

extension Binding {

    func isPresent<Wrapped>() -> Binding<Bool> where Value == Wrapped? {
        Binding<Bool>(
            get: { wrappedValue != nil },
            set: { if !$0 { wrappedValue = nil } }
        )
    }
}

extension View {

    func discardAlert(
        _ title: LocalizedStringKey = "Discard your changes?",
        message: LocalizedStringKey,
        keepTitle: LocalizedStringKey = "Keep editing",
        discardTitle: LocalizedStringKey = "Discard",
        isPresented: Binding<Bool>,
        onDiscard: @escaping () -> Void
    ) -> some View {
        alert(title, isPresented: isPresented) {
            Button(keepTitle, role: .cancel) {}
            Button(discardTitle, role: .destructive, action: onDiscard)
        } message: {
            Text(message)
        }
    }

    func failureAlert(
        _ title: LocalizedStringKey,
        message: String = String(localized: "Nothing was lost. Please try again."),
        isPresented: Binding<Bool>
    ) -> some View {
        alert(title, isPresented: isPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message)
        }
    }
}
