import SwiftUI

extension Binding {

    func holds<Field: Equatable>(_ field: Field) -> Binding<Bool> where Value == Field? {
        Binding<Bool>(
            get: { wrappedValue == field },
            set: { isFocused in
                if isFocused {
                    wrappedValue = field
                } else if wrappedValue == field {
                    wrappedValue = nil
                }
            }
        )
    }
}
