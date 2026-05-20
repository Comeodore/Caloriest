import SwiftUI

struct OnbSexSeg: View {

    @Binding var value: Sex?

    private static let segmentHeight: CGFloat = 34

    private static let innerPadding: CGFloat = 3

    private let options: [Option] = [
        Option(sex: .male, label: "Male"),
        Option(sex: .female, label: "Female"),
        Option(sex: .preferNotToSay, label: "Other")
    ]

    var body: some View {
        GeometryReader { proxy in
            let segmentWidth = (proxy.size.width - Self.innerPadding * 2) / CGFloat(options.count)
            ZStack(alignment: .leading) {
                AppColor.Onb.tint

                if let selectedIndex {
                    thumb(width: segmentWidth)
                        .offset(x: Self.innerPadding + segmentWidth * CGFloat(selectedIndex))
                        .animation(
                            AppMotion.standard(duration: AppMotion.Duration.onbSexSegThumb),
                            value: selectedIndex
                        )
                }

                HStack(spacing: 0) {
                    ForEach(Array(options.enumerated()), id: \.element.sex) { _, option in
                        OnbSexSegButton(
                            label: option.label,
                            isSelected: value == option.sex
                        ) {
                            value = option.sex
                        }
                    }
                }
                .padding(.horizontal, Self.innerPadding)
            }
            .clipShape(RoundedRectangle(cornerRadius: Radius.onbSexSegOuter, style: .continuous))
        }
        .frame(height: Self.segmentHeight + Self.innerPadding * 2)
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .sensoryFeedback(.selection, trigger: value)
    }

    private var selectedIndex: Int? {
        guard let value else { return nil }
        return options.firstIndex { $0.sex == value }
    }

    private func thumb(width: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: Radius.onbSexSegThumb, style: .continuous)
            .fill(AppColor.Onb.elevated)
            .frame(width: width, height: Self.segmentHeight)
            .padding(.vertical, Self.innerPadding)
            .directionalBevel(
                cornerRadius: Radius.onbSexSegThumb,
                highlight: AppColor.Onb.border,
                shadow: AppColor.Onb.borderDark
            )
            .shadow(color: AppColor.Onb.elevationShadow, radius: 4, x: 0, y: 3)
    }

    private struct Option {
        let sex: Sex
        let label: String
    }
}

private struct OnbSexSegButton: View {

    let label: String

    let isSelected: Bool

    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text(label)
                .font(.system(size: 13.5, weight: isSelected ? .semibold : .medium, design: .default))
                .tracking(-0.08)
                .foregroundStyle(isSelected ? AppColor.Onb.text : AppColor.Onb.textSec)
                .animation(AppMotion.ease(duration: 0.22), value: isSelected)
                .frame(maxWidth: .infinity)
                .frame(height: 34)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
