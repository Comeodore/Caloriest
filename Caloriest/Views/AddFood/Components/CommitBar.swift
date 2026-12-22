import SwiftUI

struct CommitBar: View {

    let count: Int
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 8) {
                Text("Next · \(count) items")
                    .font(.system(size: 15.5, weight: .semibold))
                    .kerning(-0.4)
                    .contentTransition(.numericText(value: Double(count)))
                    .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: count)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundStyle(AppColor.textOnAccent)
            .frame(height: 46)
            .padding(.horizontal, 20)
            .background(
                Capsule(style: .continuous)
                    .fill(AppColor.accentCta)
            )
            .shadow(color: Color.black.opacity(0.16), radius: 10, x: 0, y: 4)
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
