import SwiftUI

struct ProductNumberRow: View {

    let tint: Color?
    let label: LocalizedStringKey
    @Binding var text: String
    @Binding var isFocused: Bool
    let limit: NumericLimit
    let unit: LocalizedStringKey
    let placeholder: String

    var body: some View {
        NumberRow(tint: tint, label: label, unit: unit) {
            NumberRowField(
                text: $text,
                isFocused: $isFocused,
                limit: limit,
                widest: .productKcal,
                placeholder: placeholder
            )
        }
    }
}
