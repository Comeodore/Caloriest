import CaloriestShared
import SwiftUI

struct DailyTargetSegmented: View {

    private static let height: CGFloat = 32
    private static let innerPadding: CGFloat = 2

    @Binding var mode: DailyTargetEditorViewModel.Mode

    private let options: [Option] = [
        Option(mode: .auto, label: "Auto", identifier: AccessibilityID.Profile.dailyTargetModeAuto),
        Option(mode: .custom, label: "Custom", identifier: AccessibilityID.Profile.dailyTargetModeCustom)
    ]

    var body: some View {
        GeometryReader { proxy in
            let trackWidth = proxy.size.width
            let segmentWidth = (trackWidth - Self.innerPadding * 2) / CGFloat(options.count)
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: Radius.segmentedOuter, style: .continuous)
                    .fill(AppColor.bgTint)

                thumb(width: segmentWidth)
                    .offset(x: Self.innerPadding + segmentWidth * CGFloat(selectedIndex))
                    .animation(
                        AppMotion.ease(duration: AppMotion.Duration.segmentedThumb),
                        value: selectedIndex
                    )

                HStack(spacing: 0) {
                    ForEach(options, id: \.label) { option in
                        SegmentButton(
                            label: option.label,
                            isSelected: mode == option.mode
                        ) {
                            if mode != option.mode {
                                mode = option.mode
                            }
                        }
                        .frame(width: segmentWidth)
                        .accessibilityIdentifier(option.identifier)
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
        options.firstIndex { $0.mode == mode } ?? 0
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

extension DailyTargetSegmented {

    private struct Option {
        let mode: DailyTargetEditorViewModel.Mode
        let label: String
        let identifier: String
    }
}

private struct SegmentButton: View {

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
