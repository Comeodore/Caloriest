import SwiftUI

struct SaveToolbarButton: View {

    let problem: String?
    var isBusy: Bool = false
    let onProblem: () -> Void
    let onSave: () -> Void

    @Environment(\.formHint) private var hint
    @Environment(\.hintLine) private var hintLine

    var body: some View {
        Button {
            hint.act(unless: problem, onProblem: onProblem, action: onSave)
        } label: {
            Text("Save")
                .fontWeight(.semibold)
                .foregroundStyle(problem == nil ? AppColor.textLink : AppColor.textTertiary)
        }
        .disabled(isBusy)
        .withdrawsHint(of: problem)
        .background { HintLineReader { hintLine?.barButton = $0 } }
    }
}
