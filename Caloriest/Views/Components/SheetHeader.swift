import SwiftUI

extension EnvironmentValues {

    @Entry var sheetHeaderTopPadding: CGFloat = SheetHeader.topPadding
}

struct SheetHeader: View {

    static let topPadding: CGFloat = 14
    static let fullScreenTopPadding: CGFloat = 6
    static let barHeight: CGFloat = 44
    static let titleGap: CGFloat = 4

    enum LeadingControl {
        case cancel(onTap: () -> Void)
        case back(onTap: () -> Void)
    }

    let title: String
    var subtitle: String?
    var leading: LeadingControl?
    var ctaTitle: String?
    var ctaProblem: String?
    var ctaIsBusy: Bool = false
    var mealChoice: Binding<Meal>?
    var onCta: () -> Void = {}
    var onBlockedCta: () -> Void = {}

    @Environment(\.formHint) private var hint
    @Environment(\.sheetHeaderTopPadding) private var topPadding

    var body: some View {
        CenteredTitleLayout(gap: Self.titleGap) {
            leadingButton
            titleControl
                .hiddenUnderHint()
            HintCapsule()
            trailingControl
        }
        .frame(height: Self.barHeight)
        .padding(.horizontal, 16)
        .padding(.top, topPadding)
        .withdrawsHint(of: ctaProblem)
    }

    @ViewBuilder
    private var titleControl: some View {
        if let mealChoice {
            Menu {
                Picker("Meal", selection: mealChoice) {
                    ForEach(Meal.allCases) { meal in
                        Text(meal.displayName).tag(meal)
                    }
                }
            } label: {
                titleBlock
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            titleBlock
        }
    }

    private var titleBlock: some View {
        VStack(spacing: 1) {
            HStack(spacing: 5) {
                Text(title)
                    .font(AppFont.headline)
                    .kerning(-0.43)
                    .foregroundStyle(AppColor.textPrimary)
                if mealChoice != nil {
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(AppColor.textSecondary)
                }
            }
            if let subtitle {
                Text(subtitle)
                    .font(AppFont.caption1)
                    .foregroundStyle(AppColor.textSecondary)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .truncationMode(.tail)
    }

    @ViewBuilder
    private var leadingButton: some View {
        switch leading {
        case let .cancel(onTap):
            Button(action: onTap) {
                Text("Cancel")
                    .font(AppFont.body)
                    .foregroundStyle(AppColor.textPrimary)
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .floatingSurface(Capsule())
            }
            .buttonStyle(.plain)
        case let .back(onTap):
            Button(action: onTap) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(AppColor.textPrimary)
                    .frame(width: 44, height: 44)
                    .floatingSurface(Circle())
            }
            .buttonStyle(.plain)
        case nil:
            emptySide
        }
    }

    private var emptySide: some View {
        Color.clear
            .frame(width: 0, height: Self.barHeight)
    }

    @ViewBuilder
    private var trailingControl: some View {
        if let ctaTitle {
            Button {
                hint.act(unless: ctaProblem, onProblem: onBlockedCta, action: onCta)
            } label: {
                ctaLabel(ctaTitle)
            }
            .buttonStyle(.plain)
            .disabled(ctaIsBusy)
        } else {
            emptySide
        }
    }

    private var ctaIsReady: Bool {
        ctaProblem == nil && !ctaIsBusy
    }

    private func ctaLabel(_ title: String) -> some View {
        Text(title)
            .font(AppFont.headline)
            .foregroundStyle(ctaIsReady ? AppColor.textPrimary : AppColor.textTertiary)
            .animation(AppMotion.ease(duration: AppMotion.Duration.recipeCtaColor), value: ctaIsReady)
            .padding(.horizontal, 14)
            .frame(height: 44)
            .floatingSurface(Capsule())
    }
}
