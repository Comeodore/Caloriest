import SwiftUI

struct OnbTargetWeightCard: View {

    let draft: OnboardingDraftViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            OnbBento {
                VStack(spacing: 0) {
                    change
                        .padding(.top, 20)
                    wheel
                        .frame(height: WheelPicker.height)
                }
                .frame(maxWidth: .infinity)
            }
            if let healthyRangeText {
                Text(healthyRangeText)
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.Onb.textSec)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
            }
        }
    }

    @ViewBuilder private var wheel: some View {
        if let noTargetText = draft.noTargetText {
            Text(noTargetText)
                .font(AppFont.subhead)
                .foregroundStyle(AppColor.Onb.textSec)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 18)
        } else {
            WeightWheel(
                kg: Binding(
                    get: { draft.targetKg ?? WheelStart.weightKg },
                    set: { draft.targetKg = $0 }
                ),
                range: draft.targetRange ?? WeightLimits.range
            )
        }
    }

    private var change: some View {
        VStack(spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(changeText)
                    .font(AppFont.measureHero)
                    .contentTransition(.numericText(value: draft.targetDeltaKg ?? 0))
                Text("kg")
                    .font(AppFont.title3)
                    .foregroundStyle(AppColor.Onb.textSec)
            }
            .foregroundStyle(AppColor.Onb.text)
            Text(caption)
                .font(AppFont.subhead)
                .foregroundStyle(AppColor.Onb.textSec)
                .contentTransition(.opacity)
        }
        .animation(AppMotion.ease, value: draft.targetDeltaKg)
    }

    private var changeText: String {
        guard let delta = draft.targetDeltaKg else { return "—" }
        let sign = delta < 0 ? "−" : delta > 0 ? "+" : ""
        return sign + Quantity.number(abs(delta))
    }

    private var caption: String {
        guard let currentKg = draft.currentKg else { return " " }
        return String(localized: "from \(Quantity.kilograms(currentKg)) today")
    }

    private var healthyRangeText: LocalizedStringKey? {
        guard let range = draft.healthyRangeKg else { return nil }
        return "Healthy range for your height: \(Quantity.number(range.lowerBound))\u{2013}\(Quantity.kilograms(range.upperBound))"
    }
}

struct LowTargetWeightAlert: ViewModifier {

    let draft: OnboardingDraftViewModel
    @Binding var isPresented: Bool
    let onKeep: () -> Void

    func body(content: Content) -> some View {
        content.alert("Is \(Quantity.kilograms(draft.targetKg ?? 0)) right?", isPresented: $isPresented) {
            Button("Keep this target", action: onKeep)
            Button("Change", role: .cancel) {}
        } message: {
            if let range = draft.healthyRangeKg {
                Text("It is below the healthy range for your height, \(Quantity.number(range.lowerBound))\u{2013}\(Quantity.kilograms(range.upperBound)).")
            }
        }
    }
}
