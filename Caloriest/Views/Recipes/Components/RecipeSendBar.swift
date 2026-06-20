import SwiftUI

struct RecipeSendBar: View {

    let count: Int
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 8) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(AppColor.textOnAccent)
                Text("Send \(count) \(count == 1 ? "recipe" : "recipes")")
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
        .accessibilityLabel("Send \(count) \(count == 1 ? "recipe" : "recipes")")
        .accessibilityIdentifier("recipes.share.sendBar")
    }
}
