import SwiftUI
import UIKit

@MainActor
struct NumericTextField: UIViewRepresentable {

    @Binding var text: String
    var isFocused: Binding<Bool>?
    let maxIntDigits: Int
    let precision: Int
    let font: UIFont
    let textColor: UIColor
    let tintColor: UIColor
    var width: CGFloat?
    var alignment: NSTextAlignment = .right
    var placeholder: String = ""
    var placeholderColor: UIColor = .init(AppColor.textTertiary)
    var kerning: CGFloat = 0
    var accessibilityIdentifier: String?
    var accessibilityLabel: String?
    let onChange: (String) -> Void
    var onCommit: (() -> Void)?

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.delegate = context.coordinator
        field.keyboardType = precision <= 0 ? .numberPad : .decimalPad
        field.borderStyle = .none
        field.clearButtonMode = .never
        field.backgroundColor = .clear
        field.textAlignment = alignment
        field.tintColor = tintColor
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.smartDashesType = .no
        field.smartQuotesType = .no
        field.smartInsertDeleteType = .no
        if #available(iOS 17.0, *) {
            field.inlinePredictionType = .no
        }
        applyTypography(to: field)
        field.text = text
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.addTarget(
            context.coordinator,
            action: #selector(Coordinator.editingChanged(_:)),
            for: .editingChanged
        )
        field.accessibilityIdentifier = accessibilityIdentifier
        field.accessibilityLabel = accessibilityLabel
        return field
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        context.coordinator.parent = self
        if uiView.text != text {
            uiView.text = text
        }
        if uiView.textColor != textColor {
            applyTypography(to: uiView)
        }
        reconcileFocus(uiView, context: context)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView _: UITextField, context _: Context) -> CGSize? {
        if let width {
            return CGSize(width: width, height: stableHeight)
        }
        return CGSize(width: proposal.width ?? stableHeight, height: stableHeight)
    }

    private var stableHeight: CGFloat {
        ceil(font.lineHeight)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    private func applyTypography(to field: UITextField) {
        field.defaultTextAttributes = [
            .font: font,
            .kern: kerning,
            .foregroundColor: textColor
        ]
        field.textAlignment = alignment
        if !placeholder.isEmpty {
            field.attributedPlaceholder = NSAttributedString(
                string: placeholder,
                attributes: [
                    .font: font,
                    .kern: kerning,
                    .foregroundColor: placeholderColor
                ]
            )
        }
    }

    private func reconcileFocus(_ field: UITextField, context: Context) {
        guard let isFocused else { return }
        let desired = isFocused.wrappedValue
        if desired, !field.isFirstResponder, !context.coordinator.isResigning {
            field.becomeFirstResponder()
        } else if !desired, field.isFirstResponder {
            field.resignFirstResponder()
        }
    }

    @MainActor
    final class Coordinator: NSObject, UITextFieldDelegate {

        var parent: NumericTextField
        var isResigning = false

        init(parent: NumericTextField) {
            self.parent = parent
        }

        @objc
        func editingChanged(_ field: UITextField) {
            let value = field.text ?? ""
            parent.text = value
            parent.onChange(value)
        }

        func textField(
            _ textField: UITextField,
            shouldChangeCharactersIn range: NSRange,
            replacementString string: String
        ) -> Bool {
            let current = textField.text ?? ""
            guard let stringRange = Range(range, in: current) else { return true }
            let candidate = current.replacingCharacters(in: stringRange, with: string)
            let sanitized = NumericSanitizer.sanitize(
                candidate,
                maxIntDigits: parent.maxIntDigits,
                precision: parent.precision
            )
            if sanitized == candidate {
                return true
            }
            textField.text = sanitized
            let end = textField.endOfDocument
            textField.selectedTextRange = textField.textRange(from: end, to: end)
            parent.text = sanitized
            parent.onChange(sanitized)
            return false
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            if parent.isFocused?.wrappedValue != true {
                parent.isFocused?.wrappedValue = true
            }
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            isResigning = true
            if parent.isFocused?.wrappedValue != false {
                parent.isFocused?.wrappedValue = false
            }
            parent.onCommit?()
            isResigning = false
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            textField.resignFirstResponder()
            return false
        }
    }
}
