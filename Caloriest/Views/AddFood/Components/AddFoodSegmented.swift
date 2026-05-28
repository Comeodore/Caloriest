import CaloriestShared
import SwiftUI

struct AddFoodSegmented: View {

    let options: [SearchTab]
    @Binding var selection: SearchTab

    var body: some View {
        GeometryReader { proxy in
            let totalWidth = proxy.size.width
            let inset: CGFloat = 2
            let availableWidth = totalWidth - inset * 2
            let optionWidth = availableWidth / CGFloat(options.count)

            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: Radius.segmentedOuter, style: .continuous)
                    .fill(AppColor.bgTint)

                RoundedRectangle(cornerRadius: Radius.segmentedThumb, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: Radius.segmentedThumb, style: .continuous)
                            .fill(AppColor.bgElevated)
                    )
                    .directionalBevel(
                        cornerRadius: Radius.segmentedThumb,
                        highlight: AppColor.borderGlass,
                        shadow: AppColor.borderGlassDark
                    )
                    .shadow(color: Color.black.opacity(0.12), radius: 4, x: 0, y: 3)
                    .frame(width: optionWidth, height: 28)
                    .offset(x: inset + optionWidth * CGFloat(activeIndex), y: 2)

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
                        .accessibilityLabel(option.displayName)
                        .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Search.tabID(for: option))
                    }
                }
            }
            .frame(height: 32)
        }
        .frame(height: 32)
        .animation(.timingCurve(0.4, 0, 0.2, 1, duration: AppMotion.Duration.segmentedThumb), value: selection)
    }

    private var activeIndex: Int {
        max(0, options.firstIndex(of: selection) ?? 0)
    }

    private func handleTap(_ option: SearchTab) {
        guard option != selection else { return }
        selection = option
    }
}
