import SwiftUI

struct AddToMealBar: View {

    let meal: Meal
    let kcal: Double
    let problem: String?
    let isSaving: Bool
    let isTyping: Bool
    let onHideKeyboard: () -> Void
    let onAdd: () -> Void
    let onBlockedTap: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            addButton
            if isTyping {
                HideKeyboardButton(onTap: onHideKeyboard)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: isTyping)
        .animation(AppMotion.ease(duration: AppMotion.Duration.recipeCtaColor), value: problem)
    }

    private var addButton: some View {
        Button(action: handleTap) {
            label
                .font(AppFont.headline)
                .kerning(-0.4)
                .monospacedDigit()
                .foregroundStyle(isReady ? AppColor.textOnAccent : AppColor.textSecondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(surface)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var label: some View {
        if let problem {
            Text(verbatim: problem)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        } else {
            HStack(spacing: 0) {
                Text(verbatim: "\(meal.addTitle) · ")
                Text(verbatim: Quantity.kcal(kcal))
                    .contentTransition(.numericText(value: kcal))
                    .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: kcal.wholeNumber)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
    }

    @ViewBuilder
    private var surface: some View {
        if isReady {
            shape.fill(AppColor.accentCta)
        } else {
            Color.clear.floatingSurface(shape)
        }
    }

    private var isReady: Bool {
        problem == nil
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
    }

    private func handleTap() {
        guard !isSaving else { return }
        if problem == nil {
            onAdd()
        } else {
            onBlockedTap()
        }
    }
}
