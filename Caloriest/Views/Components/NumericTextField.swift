import OSLog
import SwiftUI
import UIKit

@MainActor
struct NumericTextField: UIViewRepresentable {

    nonisolated static let logger: Logger = .caloriest(.numericField)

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
    var contentInsets: UIEdgeInsets = .zero
    var accessibilityIdentifier: String?
    var accessibilityLabel: String?
    let onChange: (String) -> Void
    var onCommit: (() -> Void)?

    func makeUIView(context: Context) -> UITextField {
        let field = CaretEndTextField()
        field.delegate = context.coordinator
        field.contentInsets = contentInsets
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
        context.coordinator.field = field
        field.onWindowAttach = { [weak coordinator = context.coordinator] in
            coordinator?.scheduleReconcile()
        }
        return field
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        context.coordinator.parent = self
        if let field = uiView as? CaretEndTextField, field.contentInsets != contentInsets {
            field.contentInsets = contentInsets
        }
        if uiView.text != text {
            uiView.text = text
        }
        if uiView.textColor != textColor {
            applyTypography(to: uiView)
        }
        context.coordinator.scheduleReconcileIfNeeded()
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView _: UITextField, context _: Context) -> CGSize? {
        if let width {
            return CGSize(width: width, height: stableHeight)
        }
        return CGSize(width: proposal.width ?? stableHeight, height: stableHeight)
    }

    private var stableHeight: CGFloat {
        ceil(font.lineHeight) + contentInsets.top + contentInsets.bottom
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
            let paragraphStyle = NSMutableParagraphStyle()
            paragraphStyle.alignment = alignment
            field.attributedPlaceholder = NSAttributedString(
                string: placeholder,
                attributes: [
                    .font: font,
                    .kern: kerning,
                    .foregroundColor: placeholderColor,
                    .paragraphStyle: paragraphStyle
                ]
            )
        }
    }

    @MainActor
    final class Coordinator: NSObject, UITextFieldDelegate {

        var parent: NumericTextField
        weak var field: CaretEndTextField?
        private var reconcileScheduled = false
        private var justResigned = false

        init(parent: NumericTextField) {
            self.parent = parent
        }

        func scheduleReconcileIfNeeded() {
            guard let field, let isFocused = parent.isFocused, field.window != nil else { return }
            guard isFocused.wrappedValue != field.isFirstResponder else { return }
            scheduleReconcile()
        }

        func scheduleReconcile() {
            guard !reconcileScheduled else { return }
            reconcileScheduled = true
            Task { @MainActor in
                self.reconcileScheduled = false
                self.reconcileFocus()
            }
        }

        private func reconcileFocus() {
            guard let field, let isFocused = parent.isFocused, field.window != nil else { return }
            let desired = isFocused.wrappedValue
            if desired, !field.isFirstResponder {
                if justResigned {
                    NumericTextField.logger.debug("[NumericField] focus.skipBecome justResigned")
                    return
                }
                NumericTextField.logger.debug("[NumericField] focus.become")
                field.becomeFirstResponder()
            } else if !desired, field.isFirstResponder {
                NumericTextField.logger.debug("[NumericField] focus.resign")
                field.resignFirstResponder()
            }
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
            justResigned = false
            let binding = parent.isFocused
            Task { @MainActor in
                if binding?.wrappedValue != true {
                    binding?.wrappedValue = true
                }
            }
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            justResigned = true
            parent.onCommit?()
            let binding = parent.isFocused
            Task { @MainActor in
                if binding?.wrappedValue != false {
                    binding?.wrappedValue = false
                }
                self.justResigned = false
            }
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            textField.resignFirstResponder()
            return false
        }
    }
}

final class CaretEndTextField: UITextField {

    var contentInsets: UIEdgeInsets = .zero
    var onWindowAttach: (() -> Void)?

    private var acquiringFocus = false

    override func textRect(forBounds bounds: CGRect) -> CGRect {
        super.textRect(forBounds: bounds.inset(by: contentInsets))
    }

    override func editingRect(forBounds bounds: CGRect) -> CGRect {
        super.editingRect(forBounds: bounds.inset(by: contentInsets))
    }

    override func placeholderRect(forBounds bounds: CGRect) -> CGRect {
        super.placeholderRect(forBounds: bounds.inset(by: contentInsets))
    }

    override func becomeFirstResponder() -> Bool {
        let wasFirstResponder = isFirstResponder
        let became = super.becomeFirstResponder()
        if became, !wasFirstResponder {
            acquiringFocus = true
            Task { @MainActor in
                self.acquiringFocus = false
            }
        }
        return became
    }

    override func closestPosition(to point: CGPoint) -> UITextPosition? {
        if acquiringFocus {
            return endOfDocument
        }
        return super.closestPosition(to: point)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            onWindowAttach?()
        }
    }
}
