import SwiftUI
import UIKit

@MainActor
struct NumericTextField: UIViewRepresentable {

    @Binding var text: String
    var isFocused: Binding<Bool>?
    let limit: NumericLimit
    let font: UIFont
    let textColor: UIColor
    let tintColor: UIColor
    var width: CGFloat?
    var alignment: NSTextAlignment = .right
    var placeholder: String = ""
    var placeholderColor: UIColor = .init(AppColor.textTertiary)
    var kerning: CGFloat = 0
    var contentInsets: UIEdgeInsets = .zero
    var selectsTextOnFocus: Bool = false
    let onChange: (String) -> Void
    var onCommit: (() -> Void)?

    func makeUIView(context: Context) -> CaretEndTextField {
        let field = CaretEndTextField()
        field.delegate = context.coordinator
        field.contentInsets = contentInsets
        field.selectsTextOnFocus = selectsTextOnFocus
        field.keyboardType = limit.precision <= 0 ? .numberPad : .decimalPad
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
        field.text = DecimalText.shown(text)
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.addTarget(
            context.coordinator,
            action: #selector(Coordinator.editingChanged(_:)),
            for: .editingChanged
        )
        context.coordinator.field = field
        context.coordinator.hint = context.environment.formHint
        field.onWindowAttach = { [weak coordinator = context.coordinator] in
            coordinator?.scheduleReconcile()
        }
        return field
    }

    func updateUIView(_ uiView: CaretEndTextField, context: Context) {
        context.coordinator.parent = self
        context.coordinator.hint = context.environment.formHint
        if uiView.contentInsets != contentInsets {
            uiView.contentInsets = contentInsets
        }
        let shown = DecimalText.shown(text)
        if uiView.text != shown {
            uiView.text = shown
        }
        if uiView.textColor != textColor || (uiView.idlePlaceholder?.string ?? "") != placeholder {
            applyTypography(to: uiView)
        }
        context.coordinator.scheduleReconcileIfNeeded()
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView _: CaretEndTextField, context _: Context) -> CGSize? {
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

    private func applyTypography(to field: CaretEndTextField) {
        field.defaultTextAttributes = [
            .font: font,
            .kern: kerning,
            .foregroundColor: textColor
        ]
        field.textAlignment = alignment
        if !placeholder.isEmpty {
            let paragraphStyle = NSMutableParagraphStyle()
            paragraphStyle.alignment = alignment
            field.idlePlaceholder = NSAttributedString(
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
        var hint: Binding<FormHint?> = .constant(nil)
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
                    return
                }
                field.becomeFirstResponder()
            } else if !desired, field.isFirstResponder {
                Task { @MainActor in self.resignUnlessTakenOver() }
            }
        }

        private func resignUnlessTakenOver() {
            guard let field, field.isFirstResponder, parent.isFocused?.wrappedValue == false else { return }
            field.resignFirstResponder()
        }

        @objc
        func editingChanged(_ field: UITextField) {
            let value = DecimalText.canonical(field.text ?? "")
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
            let digits = NumericSanitizer.wholeDigits(in: candidate)
            guard digits <= max(parent.limit.intDigits, NumericSanitizer.wholeDigits(in: current)) else {
                hint.tell(parent.limit.message)
                return false
            }
            let sanitized = NumericSanitizer.sanitize(candidate, precision: parent.limit.precision)
            let shown = DecimalText.shown(sanitized)
            if shown == candidate {
                return true
            }
            textField.text = shown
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

    private static let handleReach: CGFloat = 8

    var contentInsets: UIEdgeInsets = .zero
    var selectsTextOnFocus = false
    var onWindowAttach: (() -> Void)?

    var idlePlaceholder: NSAttributedString? {
        didSet { syncPlaceholder() }
    }

    private var acquiringFocus = false
    private var isSettlingEditor = false
    private var scrollObservation: NSKeyValueObservation?

    override init(frame: CGRect) {
        super.init(frame: frame)
        let tap = GlideStoppingTap(target: self, action: #selector(showWhole))
        tap.cancelsTouchesInView = false
        addGestureRecognizer(tap)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func textRect(forBounds bounds: CGRect) -> CGRect {
        super.textRect(forBounds: bounds.inset(by: contentInsets))
    }

    override func editingRect(forBounds bounds: CGRect) -> CGRect {
        super.editingRect(forBounds: bounds.inset(by: contentInsets))
    }

    override func placeholderRect(forBounds bounds: CGRect) -> CGRect {
        textRect(forBounds: bounds)
    }

    override func becomeFirstResponder() -> Bool {
        let wasFirstResponder = isFirstResponder
        let became = super.becomeFirstResponder()
        if became, !wasFirstResponder {
            acquiringFocus = true
            syncPlaceholder()
            followScrolling()
            Task { @MainActor in
                self.acquiringFocus = false
                if self.selectsTextOnFocus, self.isFirstResponder {
                    self.selectAll(nil)
                    self.keepSelectionHandlesWhole()
                }
            }
        }
        return became
    }

    override func resignFirstResponder() -> Bool {
        let resigned = super.resignFirstResponder()
        if resigned {
            scrollObservation = nil
            syncPlaceholder()
        }
        return resigned
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        keepSelectionHandlesWhole()
    }

    private func keepSelectionHandlesWhole() {
        guard selectsTextOnFocus, !isSettlingEditor,
              let editor = subviews.lazy.compactMap({ $0 as? UIScrollView }).first else { return }
        isSettlingEditor = true
        defer { isSettlingEditor = false }
        editor.layoutIfNeeded()
        editor.clipsToBounds = editor.contentSize.width > editor.bounds.width
    }

    private func followScrolling() {
        guard let list = enclosingScrollView else { return }
        scrollObservation = list.observe(\.contentOffset) { [weak self] list, _ in
            MainActor.assumeIsolated {
                self?.hideSelectionHandles(outside: list)
            }
        }
    }

    private func hideSelectionHandles(outside list: UIScrollView) {
        let field = convert(bounds, to: list)
        let visible = list.bounds.inset(by: list.adjustedContentInset)
        let isWhole = field.minY - Self.handleReach >= visible.minY && field.maxY <= visible.maxY + Self.handleReach
        for case let selection as UITextSelectionDisplayInteraction in interactions {
            selection.handleViews.forEach { $0.isHidden = !isWhole }
        }
        keepSelectionHandlesWhole()
    }

    @objc
    private func showWhole() {
        guard isFirstResponder, !acquiringFocus, let list = enclosingScrollView else { return }
        list.scrollRectToVisible(convert(bounds, to: list), animated: true)
    }

    private var enclosingScrollView: UIScrollView? {
        sequence(first: self as UIView, next: \.superview).lazy.compactMap { $0 as? UIScrollView }.first
    }

    private func syncPlaceholder() {
        attributedPlaceholder = isFirstResponder ? nil : idlePlaceholder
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

private final class GlideStoppingTap: UITapGestureRecognizer {

    override func canPrevent(_: UIGestureRecognizer) -> Bool {
        false
    }

    override func canBePrevented(by _: UIGestureRecognizer) -> Bool {
        false
    }
}
