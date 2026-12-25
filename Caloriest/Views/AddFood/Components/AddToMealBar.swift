import SwiftUI

struct AddToMealBar: View {

    let meal: Meal
    let kcal: Double
    let problem: String?
    let isSaving: Bool
    let isTyping: Bool
    let onBlocked: () -> Void
    let onAdd: () -> Void

    var body: some View {
        KeyboardBar(isTyping: isTyping) {
            Button(action: handleTap) { label }
                .buttonStyle(.main(isReady: problem == nil))
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.recipeCtaColor), value: problem)
    }

    @ViewBuilder
    private var label: some View {
        if let problem {
            Text(verbatim: problem)
                .transition(.opacity)
        } else {
            HStack(spacing: 0) {
                Text(verbatim: "\(meal.addTitle) · ")
                Text(verbatim: Quantity.kcal(kcal))
                    .contentTransition(.numericText(value: kcal))
            }
            .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: kcal.wholeNumber)
            .transition(.opacity)
        }
    }

    private func handleTap() {
        guard !isSaving else { return }
        guard problem == nil else {
            onBlocked()
            return
        }
        onAdd()
    }
}
