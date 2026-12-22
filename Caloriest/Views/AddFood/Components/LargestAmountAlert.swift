import SwiftUI

extension View {

    func largestAmountAlert(isPresented: Binding<Bool>, isLiquid: Bool, onAcknowledge: @escaping () -> Void) -> some View {
        let amount = Quantity.amount(PortionClamp.portion.cap, isLiquid: isLiquid)
        return alert("That's a large amount", isPresented: isPresented) {
            Button("OK", role: .cancel, action: onAcknowledge)
        } message: {
            Text("The largest amount is \(amount).")
        }
    }
}
