import SwiftUI

enum HintToastPlace {

    case ownHeader
    case navigationBar
    case tabHeader
}

extension EnvironmentValues {

    @Entry var formHint: Binding<FormHint?> = .constant(nil)
    @Entry var shownHint: FormHint?
    @Entry var hintLine: HintLine?

    var isHintShown: Bool {
        shownHint != nil
    }
}

extension Binding where Value == FormHint? {

    func tell(_ problem: String) {
        guard wrappedValue?.text != problem else { return }
        wrappedValue = .problem(problem)
    }

    func withdraw(_ problem: String?) {
        guard let problem, wrappedValue?.text == problem else { return }
        wrappedValue = nil
    }

    func act(unless problem: String?, onProblem: () -> Void, action: () -> Void) {
        Wheels.settle()
        guard let problem else {
            action()
            return
        }
        tell(problem)
        onProblem()
    }
}

extension View {

    func hintToast(_ hint: Binding<FormHint?>, over place: HintToastPlace = .ownHeader) -> some View {
        modifier(HintToast(hint: hint, place: place))
            .environment(\.formHint, hint)
            .environment(\.shownHint, hint.wrappedValue)
    }

    func withdrawsHint(of problem: String?) -> some View {
        modifier(HintWithdrawal(problem: problem))
    }

    func hintOnProblem(_ problem: String?, in hint: Binding<FormHint?>) -> some View {
        onChange(of: problem) { _, problem in
            hint.wrappedValue = problem.map(FormHint.problem)
        }
    }
}

private struct HintWithdrawal: ViewModifier {

    let problem: String?

    @Environment(\.formHint) private var hint

    func body(content: Content) -> some View {
        content.onChange(of: problem) { old, _ in
            hint.withdraw(old)
        }
    }
}

private struct HintToast: ViewModifier {

    private static let shownFor: Duration = .seconds(2.6)

    @Binding var hint: FormHint?
    let place: HintToastPlace

    @State private var line = HintLine()

    func body(content: Content) -> some View {
        content
            .environment(\.hintLine, line)
            .background { HintLineReader { line.screen = $0 } }
            .overlay(alignment: .top) {
                switch place {
                case .ownHeader:
                    EmptyView()
                case .navigationBar:
                    HintSlot(leading: 106, trailing: 90)
                        .padding(.top, line.barTop)
                case .tabHeader:
                    HintSlot(leading: 12, trailing: 120)
                }
            }
            .task(id: hint) {
                guard hint != nil, (try? await Task.sleep(for: Self.shownFor)) != nil else { return }
                hint = nil
            }
    }
}
