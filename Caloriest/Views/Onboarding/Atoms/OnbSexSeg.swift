import CaloriestShared
import SwiftUI

struct OnbSexSeg: View {

    private struct Option {
        let sex: Sex
        let label: String
        let weight: CGFloat
    }

    private static let segmentHeight: CGFloat = 34
    private static let innerPadding: CGFloat = 3
    private static let dividerHeight: CGFloat = 18
    private static let dividerWidth: CGFloat = 1

    @Binding var value: Sex?

    private let options: [Option] = [
        Option(sex: .male, label: "Male", weight: 1.0),
        Option(sex: .female, label: "Female", weight: 1.1),
        Option(sex: .preferNotToSay, label: "Prefer not to say", weight: 1.55)
    ]

    var body: some View {
        GeometryReader { proxy in
            let widths = segmentWidths(trackWidth: proxy.size.width)
            let offsets = segmentOffsets(widths: widths)
            ZStack(alignment: .leading) {
                AppColor.Onb.tint

                dividers(offsets: offsets, widths: widths, height: proxy.size.height)

                if let selectedIndex {
                    thumb(width: widths[selectedIndex])
                        .offset(x: offsets[selectedIndex])
                        .animation(
                            AppMotion.standard(duration: AppMotion.Duration.onbSexSegThumb),
                            value: selectedIndex
                        )
                }

                HStack(spacing: 0) {
                    ForEach(Array(options.enumerated()), id: \.element.sex) { idx, option in
                        OnbSexSegButton(
                            label: option.label,
                            isSelected: value == option.sex
                        ) {
                            value = option.sex
                        }
                        .frame(width: widths[idx])
                        .accessibilityIdentifier(AccessibilityID.Onboarding.About.sexButtonID(for: option.sex))
                    }
                }
                .padding(.horizontal, Self.innerPadding)
            }
            .clipShape(RoundedRectangle(cornerRadius: Radius.onbSexSegOuter, style: .continuous))
        }
        .frame(height: Self.segmentHeight + Self.innerPadding * 2)
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Onboarding.About.sexSegmented)
    }

    private func segmentWidths(trackWidth: CGFloat) -> [CGFloat] {
        let usable = max(trackWidth - Self.innerPadding * 2, 0)
        let totalWeight = options.reduce(0) { $0 + $1.weight }
        return options.map { usable * ($0.weight / totalWeight) }
    }

    private func segmentOffsets(widths: [CGFloat]) -> [CGFloat] {
        var offsets: [CGFloat] = []
        var running: CGFloat = Self.innerPadding
        for width in widths {
            offsets.append(running)
            running += width
        }
        return offsets
    }

    private func dividers(offsets: [CGFloat], widths: [CGFloat], height: CGFloat) -> some View {
        ForEach(0..<(options.count - 1), id: \.self) { gap in
            let boundaryX = offsets[gap] + widths[gap]
            let neighbourSelected = selectedIndex == gap || selectedIndex == gap + 1
            Capsule(style: .continuous)
                .fill(AppColor.Onb.separator)
                .frame(width: Self.dividerWidth, height: Self.dividerHeight)
                .opacity(neighbourSelected ? 0 : 0.9)
                .position(x: boundaryX, y: height / 2)
                .animation(
                    AppMotion.ease(duration: AppMotion.Duration.onbSexSegThumb),
                    value: selectedIndex
                )
                .allowsHitTesting(false)
        }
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
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .allowsTightening(true)
                .padding(.horizontal, 6)
                .animation(AppMotion.ease(duration: 0.22), value: isSelected)
                .frame(maxWidth: .infinity)
                .frame(height: 34)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
