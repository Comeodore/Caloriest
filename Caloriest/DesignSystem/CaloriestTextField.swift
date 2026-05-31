import CaloriestShared
import OSLog
import SwiftUI
import UIKit

@MainActor
struct CaloriestTextField<Focus: Hashable>: UIViewRepresentable {

    struct ToolbarSpec {
        let doneIdentifier: String?
        let previousIdentifier: String?
        let nextIdentifier: String?
        let onDone: () -> Void
        let onPrevious: () -> Void
        let onNext: () -> Void
        let previousEnabled: Bool
        let nextEnabled: Bool
    }

    @Binding var text: String
    let field: Focus
    @Binding var focusedField: Focus?

    let placeholder: String
    let font: UIFont
    let textColor: UIColor
    let tintColor: UIColor
    let textAlignment: NSTextAlignment
    let keyboardType: UIKeyboardType
    let kerning: CGFloat?
    let maxLength: Int?
    let accessibilityIdentifier: String?
    let accessibilityLabel: String?
    let toolbar: ToolbarSpec?

    func makeCoordinator() -> Coordinator {
        Coordinator(
            text: $text,
            field: field,
            focusedField: $focusedField,
            maxLength: maxLength,
            kerning: kerning,
            toolbar: toolbar
        )
    }

    func makeUIView(context: Context) -> UITextField {
        let textField = UITextField()
        textField.delegate = context.coordinator
        textField.borderStyle = .none
        textField.backgroundColor = .clear
        textField.adjustsFontForContentSizeCategory = false
        textField.autocorrectionType = .no
        textField.spellCheckingType = .no
        textField.setContentHuggingPriority(.defaultLow, for: .horizontal)
        textField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        textField.addTarget(
            context.coordinator,
            action: #selector(Coordinator.editingChanged(_:)),
            for: .editingChanged
        )
        if let toolbar {
            textField.inputAccessoryView = context.coordinator.makeAccessoryToolbar(toolbar)
        }
        return textField
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        context.coordinator.update(
            text: $text,
            focusedField: $focusedField,
            toolbar: toolbar
        )

        uiView.keyboardType = keyboardType
        uiView.textAlignment = textAlignment
        uiView.font = font
        uiView.textColor = textColor
        uiView.tintColor = tintColor
        uiView.accessibilityIdentifier = accessibilityIdentifier
        uiView.accessibilityLabel = accessibilityLabel

        applyText(text, to: uiView)
        applyPlaceholder(placeholder, to: uiView)
        context.coordinator.scheduleFocusReconcile(field: field, on: uiView)
    }

    private func applyText(_ value: String, to uiView: UITextField) {
        let rendered = uiView.attributedText?.string ?? uiView.text ?? ""
        guard rendered != value else { return }
        uiView.attributedText = attributed(value)
    }

    private func applyPlaceholder(_ value: String, to uiView: UITextField) {
        var attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: AppUIColor.textTertiary
        ]
        if let kerning {
            attributes[.kern] = kerning
        }
        uiView.attributedPlaceholder = NSAttributedString(string: value, attributes: attributes)
    }

    private func attributed(_ value: String) -> NSAttributedString {
        var attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: textColor
        ]
        if let kerning {
            attributes[.kern] = kerning
        }
        return NSAttributedString(string: value, attributes: attributes)
    }

    @MainActor
    final class Coordinator: NSObject, UITextFieldDelegate {

        private var text: Binding<String>
        private let field: Focus
        private var focusedField: Binding<Focus?>
        private let maxLength: Int?
        private let kerning: CGFloat?
        private var toolbar: ToolbarSpec?

        private var isUpdatingFocusProgrammatically = false
        private var desiredFocus: Focus?

        init(
            text: Binding<String>,
            field: Focus,
            focusedField: Binding<Focus?>,
            maxLength: Int?,
            kerning: CGFloat?,
            toolbar: ToolbarSpec?
        ) {
            self.text = text
            self.field = field
            self.focusedField = focusedField
            self.maxLength = maxLength
            self.kerning = kerning
            self.toolbar = toolbar
            self.desiredFocus = focusedField.wrappedValue
        }

        func update(
            text: Binding<String>,
            focusedField: Binding<Focus?>,
            toolbar: ToolbarSpec?
        ) {
            self.text = text
            self.focusedField = focusedField
            self.toolbar = toolbar
            self.desiredFocus = focusedField.wrappedValue
        }

        @objc
        func editingChanged(_ sender: UITextField) {
            text.wrappedValue = sender.text ?? ""
        }

        func textField(
            _ textField: UITextField,
            shouldChangeCharactersIn range: NSRange,
            replacementString string: String
        ) -> Bool {
            guard let maxLength else { return true }
            let current = textField.text ?? ""
            guard let stringRange = Range(range, in: current) else { return true }
            let updated = current.replacingCharacters(in: stringRange, with: string)
            return updated.count <= maxLength
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            guard !isUpdatingFocusProgrammatically else { return }
            desiredFocus = field
            if focusedField.wrappedValue != field {
                focusedField.wrappedValue = field
            }
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            guard !isUpdatingFocusProgrammatically else { return }
            if desiredFocus == field {
                desiredFocus = nil
            }
            if focusedField.wrappedValue == field {
                focusedField.wrappedValue = nil
            }
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            textField.resignFirstResponder()
            return true
        }

        func scheduleFocusReconcile(field: Focus, on textField: UITextField) {
            Task { @MainActor [weak textField] in
                guard let textField else { return }
                let shouldFocus = self.desiredFocus == field
                if shouldFocus, !textField.isFirstResponder {
                    self.isUpdatingFocusProgrammatically = true
                    textField.becomeFirstResponder()
                    self.isUpdatingFocusProgrammatically = false
                } else if !shouldFocus, textField.isFirstResponder {
                    self.isUpdatingFocusProgrammatically = true
                    textField.resignFirstResponder()
                    self.isUpdatingFocusProgrammatically = false
                }
            }
        }

        func makeAccessoryToolbar(_ spec: ToolbarSpec) -> UIToolbar {
            let bar = UIToolbar(
                frame: CGRect(x: 0, y: 0, width: UIScreen.main.bounds.width, height: 44)
            )
            bar.autoresizingMask = .flexibleWidth

            let previous = UIBarButtonItem(
                image: UIImage(systemName: "chevron.up"),
                style: .plain,
                target: self,
                action: #selector(handlePrevious)
            )
            previous.isEnabled = spec.previousEnabled
            previous.accessibilityIdentifier = spec.previousIdentifier
            previous.accessibilityLabel = "Previous field"

            let next = UIBarButtonItem(
                image: UIImage(systemName: "chevron.down"),
                style: .plain,
                target: self,
                action: #selector(handleNext)
            )
            next.isEnabled = spec.nextEnabled
            next.accessibilityIdentifier = spec.nextIdentifier
            next.accessibilityLabel = "Next field"

            let flexible = UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil)

            let done = UIBarButtonItem(
                barButtonSystemItem: .done,
                target: self,
                action: #selector(handleDone)
            )
            done.accessibilityIdentifier = spec.doneIdentifier
            done.accessibilityLabel = "Done"

            bar.items = [previous, next, flexible, done]
            bar.sizeToFit()
            return bar
        }

        @objc
        private func handleDone() {
            CaloriestTextFieldLog.logger.info("[AddFood] CaloriestTextField.toolbarDone")
            toolbar?.onDone()
        }

        @objc
        private func handlePrevious() {
            CaloriestTextFieldLog.logger.info("[AddFood] CaloriestTextField.toolbarPrevious")
            toolbar?.onPrevious()
        }

        @objc
        private func handleNext() {
            CaloriestTextFieldLog.logger.info("[AddFood] CaloriestTextField.toolbarNext")
            toolbar?.onNext()
        }
    }
}

enum CaloriestTextFieldLog {
    static let logger: Logger = .caloriest(.addFood)
}

extension UIFont {

    func rounded() -> UIFont {
        guard let descriptor = fontDescriptor.withDesign(.rounded) else { return self }
        return UIFont(descriptor: descriptor, size: pointSize)
    }

    func monospacedDigits() -> UIFont {
        let feature: [UIFontDescriptor.FeatureKey: Int] = [
            .type: kNumberSpacingType,
            .selector: kMonospacedNumbersSelector
        ]
        let descriptor = fontDescriptor.addingAttributes([.featureSettings: [feature]])
        return UIFont(descriptor: descriptor, size: pointSize)
    }
}

enum AppUIColor {

    static let textPrimary = resolved("text.primary")
    static let textSecondary = resolved("text.secondary")
    static let textTertiary = resolved("text.tertiary")
    static let accentSystem = resolved("accent.system")

    private static func resolved(_ name: String) -> UIColor {
        UIColor(named: name) ?? .label
    }
}
