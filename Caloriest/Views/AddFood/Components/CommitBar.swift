import SwiftUI

struct CommitBar: View {

    let count: Int
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.22))
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white)
                }
                .frame(width: 21, height: 21)
                Text("Add \(count) \(count == 1 ? "item" : "items")")
                    .font(.system(size: 15.5, weight: .semibold, design: .default))
                    .kerning(-0.4)
                    .contentTransition(.numericText(value: Double(count)))
                    .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: count)
            }
            .foregroundStyle(AppColor.textOnAccent)
            .frame(height: 46)
            .padding(.leading, 14)
            .padding(.trailing, 18)
            .background(
                Capsule(style: .continuous)
                    .fill(AppColor.accentCta)
            )
            .shadow(color: Color.black.opacity(0.16), radius: 10, x: 0, y: 4)
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add \(count) \(count == 1 ? "item" : "items")")
        .accessibilityIdentifier("addFoodSheet.commitBar")
    }
}
