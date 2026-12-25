import SwiftUI

struct RecipeStepProgress: View {

    static let gapBelow: CGFloat = 12

    private static let totalSteps = 3

    let step: Int

    @State private var filledSteps: Int

    init(step: Int) {
        self.step = step
        _filledSteps = State(initialValue: step - 1)
    }

    var body: some View {
        ProgressCapsule(step: filledSteps, total: Self.totalSteps)
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 8)
            .onAppear { filledSteps = step }
    }
}
