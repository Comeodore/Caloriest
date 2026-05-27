import CaloriestShared
import SwiftUI

struct CaloriestTabBar: View {

    private static let barHeight: CGFloat = 56
    private static let barRadius: CGFloat = 28
    private static let innerHorizontalPadding: CGFloat = 4
    private static let iconSize: CGFloat = 24
    private static let labelTopGap: CGFloat = 2
    private static let buttonVerticalPadding: CGFloat = 6
    private static let labelKerning: CGFloat = 0.06
    private static let colorSwapDuration: Double = 0.2

    @Binding var selected: MainTab

    var body: some View {
        Group {
            if #available(iOS 26.0, *) {
                GlassEffectContainer {
                    barRow
                        .frame(height: Self.barHeight)
                        .glassEffect(
                            .regular,
                            in: RoundedRectangle(
                                cornerRadius: Self.barRadius,
                                style: .continuous
                            )
                        )
                }
            } else {
                barRow
                    .frame(height: Self.barHeight)
                    .background(
                        .ultraThinMaterial,
                        in: RoundedRectangle(
                            cornerRadius: Self.barRadius,
                            style: .continuous
                        )
                    )
                    .overlay(
                        RoundedRectangle(
                            cornerRadius: Self.barRadius,
                            style: .continuous
                        )
                        .fill(AppColor.bgElevated)
                    )
                    .directionalBevel(
                        cornerRadius: Self.barRadius,
                        highlight: AppColor.borderGlass,
                        shadow: AppColor.borderGlassDark
                    )
                    .clipShape(
                        RoundedRectangle(
                            cornerRadius: Self.barRadius,
                            style: .continuous
                        )
                    )
            }
        }
        .shadow(color: Color.black.opacity(0.08), radius: 12, x: 0, y: 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.TabBar.view)
    }

    private var barRow: some View {
        HStack(spacing: 0) {
            ForEach(MainTab.allCases) { tab in
                tabButton(for: tab)
            }
        }
        .padding(.horizontal, Self.innerHorizontalPadding)
    }

    private func tabButton(for tab: MainTab) -> some View {
        let isActive = selected == tab
        return Button {
            if selected != tab {
                selected = tab
            }
        } label: {
            VStack(spacing: Self.labelTopGap) {
                icon(for: tab, isActive: isActive)

                Text(tab.label)
                    .font(AppFont.tabBarLabel)
                    .kerning(Self.labelKerning)
                    .foregroundStyle(
                        isActive ? AppColor.accentSystem : AppColor.textSecondary
                    )
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, Self.buttonVerticalPadding)
            .contentShape(Rectangle())
            .animation(AppMotion.ease(duration: Self.colorSwapDuration), value: isActive)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(AccessibilityID.TabBar.tabID(for: tab))
    }

    @ViewBuilder
    private func icon(for tab: MainTab, isActive: Bool) -> some View {
        let tint: Color = isActive ? AppColor.accentSystem : AppColor.textSecondary
        switch tab {
        case .calories:
            FlameIcon(
                size: Self.iconSize,
                color: tint,
                filled: isActive
            )
        case .profile:
            PersonCropCircleIcon(
                size: Self.iconSize,
                color: tint
            )
        }
    }

}
