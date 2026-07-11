import CaloriestShared
import SwiftUI
import UIKit

@MainActor
struct QuickAddNameField: UIViewRepresentable {

    static let defaultMaxLength = 60
    static let defaultAutoFocusDelayMs = 140

    @Binding var text: String
    let placeholder: String
    var isFocused: Binding<Bool>?
    var maxLength: Int = QuickAddNameField.defaultMaxLength
    var accessibilityIdentifier: String = AccessibilityID.AddFoodSheet.QuickAdd.nameField
    var accessibilityLabel: String = "Name"
    var focusOnAppear: Bool = false
    var autoFocusDelayMs: Int = QuickAddNameField.defaultAutoFocusDelayMs
    var onReturn: (() -> Void)?

    func makeUIView(context: Context) -> UITextField {
        let field = WindowAwareTextField()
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
        field.accessibilityIdentifier = accessibilityIdentifier
        field.accessibilityLabel = accessibilityLabel
        context.coordinator.field = field
        field.onWindowAttach = { [weak coordinator = context.coordinator] in
            coordinator?.scheduleReconcile()
        }
        if focusOnAppear {
            scheduleAutoFocus(on: field, coordinator: context.coordinator)
        }
        return field
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        context.coordinator.text = $text
        context.coordinator.maxLength = maxLength
        context.coordinator.onReturn = onReturn
        context.coordinator.isFocused = isFocused
        if uiView.text != text {
            uiView.text = text
        }
        context.coordinator.scheduleReconcileIfNeeded()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text, maxLength: maxLength, onReturn: onReturn, isFocused: isFocused)
    }

    private func scheduleAutoFocus(on field: UITextField, coordinator: Coordinator) {
        guard !coordinator.didAutoFocus else { return }
        coordinator.didAutoFocus = true
        let delay = autoFocusDelayMs
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(delay))
            field.becomeFirstResponder()
        }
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
        var maxLength: Int
        var onReturn: (() -> Void)?
        var isFocused: Binding<Bool>?
        weak var field: WindowAwareTextField?
        var didAutoFocus = false
        private var reconcileScheduled = false

        init(text: Binding<String>, maxLength: Int, onReturn: (() -> Void)?, isFocused: Binding<Bool>?) {
            self.text = text
            self.maxLength = maxLength
            self.onReturn = onReturn
            self.isFocused = isFocused
        }

        func scheduleReconcileIfNeeded() {
            guard let field, let isFocused, field.window != nil else { return }
            guard isFocused.wrappedValue, !field.isFirstResponder else { return }
            scheduleReconcile()
        }

        func scheduleReconcile() {
            guard !reconcileScheduled else { return }
            reconcileScheduled = true
            Task { @MainActor in
                self.reconcileScheduled = false
                self.reconcile()
            }
        }

        private func reconcile() {
            guard let field, let isFocused, field.window != nil else { return }
            if isFocused.wrappedValue, !field.isFirstResponder {
                field.becomeFirstResponder()
            }
        }

        @objc
        func editingChanged(_ field: UITextField) {
            text.wrappedValue = field.text ?? ""
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            let binding = isFocused
            Task { @MainActor in
                if binding?.wrappedValue != true {
                    binding?.wrappedValue = true
                }
            }
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            let binding = isFocused
            Task { @MainActor in
                if binding?.wrappedValue != false {
                    binding?.wrappedValue = false
                }
            }
        }

        func textField(
            _ textField: UITextField,
            shouldChangeCharactersIn range: NSRange,
            replacementString string: String
        ) -> Bool {
            let current = textField.text ?? ""
            guard let stringRange = Range(range, in: current) else { return true }
            let updated = current.replacingCharacters(in: stringRange, with: string)
            return updated.count <= maxLength || updated.count <= current.count
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            textField.resignFirstResponder()
            onReturn?()
            return false
        }
    }
}

final class WindowAwareTextField: UITextField {

    var onWindowAttach: (() -> Void)?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            onWindowAttach?()
        }
    }
}
