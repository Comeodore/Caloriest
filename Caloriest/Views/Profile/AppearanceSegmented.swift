import CaloriestShared
import SwiftUI

struct AppearanceSegmented: View {

    private static let height: CGFloat = 32
    private static let innerPadding: CGFloat = 2
    private static let dividerHeight: CGFloat = 18
    private static let dividerWidth: CGFloat = 1

    @Binding var value: String

    private let options: [Option] = [
        Option(value: "system", label: "Automatic"),
        Option(value: "light", label: "Light"),
        Option(value: "dark", label: "Dark")
    ]

    var body: some View {
        GeometryReader { proxy in
            let trackWidth = proxy.size.width
            let segmentWidth = (trackWidth - Self.innerPadding * 2) / CGFloat(options.count)
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: Radius.segmentedOuter, style: .continuous)
                    .fill(AppColor.bgTint)

                dividers(segmentWidth: segmentWidth, trackHeight: proxy.size.height)

                thumb(width: segmentWidth)
                    .offset(x: Self.innerPadding + segmentWidth * CGFloat(selectedIndex))
                    .animation(
                        AppMotion.ease(duration: AppMotion.Duration.segmentedThumb),
                        value: selectedIndex
                    )

                HStack(spacing: 0) {
                    ForEach(options, id: \.value) { option in
                        AppearanceSegmentedButton(
                            label: option.label,
                            isSelected: value == option.value
                        ) {
                            if value != option.value {
                                value = option.value
                            }
                        }
                        .frame(width: segmentWidth)
                        .accessibilityIdentifier(AccessibilityID.Profile.appearanceButtonID(for: option.value))
                    }
                }
                .padding(.horizontal, Self.innerPadding)
            }
            .clipShape(
                RoundedRectangle(cornerRadius: Radius.segmentedOuter, style: .continuous)
            )
        }
        .frame(height: Self.height)
    }

    private var selectedIndex: Int {
        options.firstIndex { $0.value == value } ?? 0
    }

    private func dividers(segmentWidth: CGFloat, trackHeight: CGFloat) -> some View {
        ForEach(0..<(options.count - 1), id: \.self) { gap in
            divider(gap: gap, segmentWidth: segmentWidth, trackHeight: trackHeight)
        }
    }

    private func divider(gap: Int, segmentWidth: CGFloat, trackHeight: CGFloat) -> some View {
        let boundaryX = Self.innerPadding + segmentWidth * CGFloat(gap + 1)
        let neighbourSelected = selectedIndex == gap || selectedIndex == gap + 1
        return Capsule(style: .continuous)
            .fill(AppColor.separator)
            .frame(width: Self.dividerWidth, height: Self.dividerHeight)
            .opacity(neighbourSelected ? 0 : 0.9)
            .position(x: boundaryX, y: trackHeight / 2)
            .animation(
                AppMotion.ease(duration: AppMotion.Duration.segmentedThumb),
                value: selectedIndex
            )
            .allowsHitTesting(false)
    }

    private func thumb(width: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: Radius.segmentedThumb, style: .continuous)
            .fill(AppColor.segmentThumb)
            .frame(width: width, height: Self.height - Self.innerPadding * 2)
            .padding(.vertical, Self.innerPadding)
            .directionalBevel(
                cornerRadius: Radius.segmentedThumb,
                highlight: AppColor.borderGlass,
                shadow: AppColor.borderGlassDark
            )
            .shadow(color: Color.black.opacity(0.12), radius: 4, x: 0, y: 3)
    }
}

extension AppearanceSegmented {

    private struct Option {
        let value: String
        let label: String
    }
}

private struct AppearanceSegmentedButton: View {

    let label: String
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text(label)
                .font(.system(size: 13, weight: isSelected ? .semibold : .medium, design: .default))
                .kerning(-0.08)
                .foregroundStyle(AppColor.textPrimary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
