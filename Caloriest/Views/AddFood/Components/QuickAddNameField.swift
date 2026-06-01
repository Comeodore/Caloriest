import CaloriestShared
import SwiftUI
import UIKit

@MainActor
struct QuickAddNameField: UIViewRepresentable {

    static let maxLength = 40

    @Binding var text: String
    let placeholder: String

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.delegate = context.coordinator
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.smartDashesType = .no
        field.smartQuotesType = .no
        field.smartInsertDeleteType = .no
        if #available(iOS 17.0, *) {
            field.inlinePredictionType = .no
        }
        field.autocapitalizationType = .sentences
        field.keyboardType = .default
        field.returnKeyType = .done
        field.borderStyle = .none
        field.clearButtonMode = .never
        field.backgroundColor = .clear
        field.tintColor = UIColor(named: "accent.system")
        field.defaultTextAttributes = Self.textAttributes
        field.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: Self.placeholderAttributes
        )
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.addTarget(
            context.coordinator,
            action: #selector(Coordinator.editingChanged(_:)),
            for: .editingChanged
        )
        field.accessibilityIdentifier = AccessibilityID.AddFoodSheet.QuickAdd.nameField
        field.accessibilityLabel = "Name"
        return field
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        context.coordinator.text = $text
        if uiView.text != text {
            uiView.text = text
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    private static var textAttributes: [NSAttributedString.Key: Any] {
        [
            .font: UIFont.systemFont(ofSize: 17, weight: .regular),
            .kern: -0.43,
            .foregroundColor: UIColor(named: "text.primary") ?? .label
        ]
    }

    private static var placeholderAttributes: [NSAttributedString.Key: Any] {
        [
            .font: UIFont.systemFont(ofSize: 17, weight: .regular),
            .kern: -0.43,
            .foregroundColor: UIColor(named: "text.tertiary") ?? .placeholderText
        ]
    }

    @MainActor
    final class Coordinator: NSObject, UITextFieldDelegate {

        var text: Binding<String>

        init(text: Binding<String>) {
            self.text = text
        }

        @objc
        func editingChanged(_ field: UITextField) {
            text.wrappedValue = field.text ?? ""
        }

        func textField(
            _ textField: UITextField,
            shouldChangeCharactersIn range: NSRange,
            replacementString string: String
        ) -> Bool {
            let current = textField.text ?? ""
            guard let stringRange = Range(range, in: current) else { return true }
            let updated = current.replacingCharacters(in: stringRange, with: string)
            return updated.count <= QuickAddNameField.maxLength
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            textField.resignFirstResponder()
            return false
        }
    }
}
