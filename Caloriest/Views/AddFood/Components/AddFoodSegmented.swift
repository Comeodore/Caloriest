import CaloriestShared
import SwiftUI

struct AddFoodSegmented: View {

    private static let height: CGFloat = 32
    private static let innerPadding: CGFloat = 2
    private static let dividerHeight: CGFloat = 18
    private static let dividerWidth: CGFloat = 1

    let options: [SearchTab]
    @Binding var selection: SearchTab

    var body: some View {
        GeometryReader { proxy in
            let trackWidth = proxy.size.width
            let segmentWidth = (trackWidth - Self.innerPadding * 2) / CGFloat(options.count)
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: Radius.segmentedOuter, style: .continuous)
                    .fill(AppColor.bgTint)

                dividers(segmentWidth: segmentWidth, trackHeight: proxy.size.height)

                thumb(width: segmentWidth)
                    .offset(x: Self.innerPadding + segmentWidth * CGFloat(activeIndex))
                    .animation(
                        AppMotion.ease(duration: AppMotion.Duration.segmentedThumb),
                        value: selection
                    )

                HStack(spacing: 0) {
                    ForEach(options) { option in
                        Button {
                            handleTap(option)
                        } label: {
                            Text(option.displayName)
                                .font(.system(
                                    size: 13,
                                    weight: option == selection ? .semibold : .medium,
                                    design: .default
                                ))
                                .foregroundStyle(AppColor.textPrimary)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .frame(width: segmentWidth)
                        .accessibilityLabel(option.displayName)
                        .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Search.tabID(for: option))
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

    private var activeIndex: Int {
        max(0, options.firstIndex(of: selection) ?? 0)
    }

    private func dividers(segmentWidth: CGFloat, trackHeight: CGFloat) -> some View {
        ForEach(0..<(options.count - 1), id: \.self) { gap in
            divider(gap: gap, segmentWidth: segmentWidth, trackHeight: trackHeight)
        }
    }

    private func divider(gap: Int, segmentWidth: CGFloat, trackHeight: CGFloat) -> some View {
        let boundaryX = Self.innerPadding + segmentWidth * CGFloat(gap + 1)
        let neighbourSelected = activeIndex == gap || activeIndex == gap + 1
        return Capsule(style: .continuous)
            .fill(AppColor.separator)
            .frame(width: Self.dividerWidth, height: Self.dividerHeight)
            .opacity(neighbourSelected ? 0 : 0.9)
            .position(x: boundaryX, y: trackHeight / 2)
            .animation(
                AppMotion.ease(duration: AppMotion.Duration.segmentedThumb),
                value: selection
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
            .shadow(color: Color.black.opacity(0.04), radius: 0.5, x: 0, y: 0)
    }

    private func handleTap(_ option: SearchTab) {
        guard option != selection else { return }
        selection = option
    }
}
