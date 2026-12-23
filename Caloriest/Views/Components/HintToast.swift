import SwiftUI

enum HintToastPlace {

    case sheetHeader
    case recipeHeader
    case navigationBar
    case tabHeader
    case onboardingHeader

    var topPadding: CGFloat {
        switch self {
        case .sheetHeader: SheetHeader.topPadding
        case .recipeHeader: SheetHeader.recipeTopPadding
        case .tabHeader: 0
        case .onboardingHeader: 61
        case .navigationBar:
            if #available(iOS 26.0, *) { 16 } else { 6 }
        }
    }
}

extension EnvironmentValues {

    @Entry var formHint: Binding<FormHint?> = .constant(nil)
}

extension Binding where Value == FormHint? {

    func tell(_ problem: String) {
        guard wrappedValue?.text != problem else { return }
        wrappedValue = .problem(problem)
    }

    func act(unless problem: String?, onProblem: () -> Void, action: () -> Void) {
        guard let problem else {
            action()
            return
        }
        tell(problem)
        onProblem()
    }
}

extension View {

    func hintToast(_ hint: Binding<FormHint?>, over place: HintToastPlace = .sheetHeader) -> some View {
        modifier(HintToast(hint: hint, place: place))
            .environment(\.formHint, hint)
    }

    func hintOnProblem(_ problem: String?, in hint: Binding<FormHint?>) -> some View {
        onChange(of: problem) { _, problem in
            hint.wrappedValue = problem.map(FormHint.problem)
        }
    }
}

private struct HintToast: ViewModifier {

    private static let titleHeight: CGFloat = 44
    private static let shownFor: Duration = .seconds(2.6)

    @Binding var hint: FormHint?
    let place: HintToastPlace

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                ZStack {
                    if let hint {
                        capsule(hint)
                            .id(hint.id)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
                .frame(height: Self.titleHeight)
                .padding(.top, place.topPadding)
                .padding(.horizontal, 16)
                .animation(AppMotion.standard(duration: AppMotion.Duration.toastIn), value: hint)
                .allowsHitTesting(false)
            }
            .task(id: hint) {
                guard hint != nil, (try? await Task.sleep(for: Self.shownFor)) != nil else { return }
                hint = nil
            }
    }

    private func capsule(_ hint: FormHint) -> some View {
        HStack(spacing: 8) {
            Image(systemName: hint.isProblem ? "exclamationmark.circle.fill" : "info.circle.fill")
                .foregroundStyle(hint.isProblem ? AppColor.destructive : AppColor.accentSystem)
            Text(hint.text)
                .foregroundStyle(AppColor.textPrimary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(AppFont.subhead.weight(.medium))
        .padding(.leading, 14)
        .padding(.trailing, 18)
        .padding(.vertical, 12)
        .floatingSurface(Capsule())
    }
}
