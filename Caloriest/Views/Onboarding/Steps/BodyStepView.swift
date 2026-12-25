import SwiftUI

struct BodyStepView: View {

    @Bindable var draft: OnboardingDraftViewModel
    let onNext: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            OnbContent {
                OnbHead(
                    title: "Height and weight",
                    sub: "Today's weight becomes the first entry of your weight log"
                )
                OnbBento {
                    HStack(alignment: .top, spacing: 0) {
                        MeasureColumn(title: "Height, cm") {
                            HeightWheel(cm: Binding(
                                get: { draft.heightCm ?? WheelStart.heightCm },
                                set: { draft.heightCm = $0 }
                            ))
                        }
                        MeasureColumn(title: "Weight, kg") {
                            WeightWheel(kg: Binding(
                                get: { draft.currentKg ?? WheelStart.weightKg },
                                set: { draft.currentKg = $0 }
                            ))
                        }
                    }
                    .padding(.horizontal, 8)
                }
                .padding(.top, 14)
                Spacer(minLength: 0)
                OnbWhy("You can correct both later in your profile")
            }
            OnbCta("Continue", onTap: onNext)
        }
        .onAppear(perform: draft.startBodyIfMissing)
    }
}

struct MeasureColumn<Wheel: View>: View {

    let title: LocalizedStringKey
    @ViewBuilder var wheel: () -> Wheel

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(AppFont.headline)
                .foregroundStyle(AppColor.Onb.text)
                .padding(.top, 16)
            wheel()
                .frame(height: WheelPicker.height)
        }
        .frame(maxWidth: .infinity)
    }
}
