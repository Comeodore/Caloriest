import SwiftUI

struct SheetHeader: View {

    static let topPadding: CGFloat = 14
    static let recipeTopPadding: CGFloat = 6

    enum LeadingControl {
        case cancel(onTap: () -> Void)
        case back(onTap: () -> Void)
    }

    let title: String
    var subtitle: String?
    let leading: LeadingControl
    var ctaTitle: String?
    var ctaProblem: String?
    var ctaIsBusy: Bool = false
    var topPadding: CGFloat = SheetHeader.topPadding
    var mealChoice: Binding<Meal>?
    var onCta: () -> Void = {}
    var onBlockedCta: () -> Void = {}

    @Environment(\.formHint) private var hint

    var body: some View {
        CenteredTitleLayout(gap: 4) {
            leadingButton
            titleControl
            trailingControl
        }
        .frame(height: 44)
        .padding(.horizontal, 8)
        .padding(.top, topPadding)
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
                    .foregroundStyle(AppColor.textLink)
                    .padding(.horizontal, 8)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        case let .back(onTap):
            Button(action: onTap) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(AppColor.textLink)
                    Text("Back")
                        .font(AppFont.body)
                        .foregroundStyle(AppColor.textLink)
                }
                .padding(.horizontal, 8)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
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
            Color.clear
                .frame(width: 0, height: 44)
        }
    }

    private var ctaIsReady: Bool {
        ctaProblem == nil && !ctaIsBusy
    }

    private func ctaLabel(_ title: String) -> some View {
        Text(title)
            .font(AppFont.headline)
            .foregroundStyle(ctaIsReady ? AppColor.textLink : AppColor.textTertiary)
            .animation(AppMotion.ease(duration: AppMotion.Duration.recipeCtaColor), value: ctaIsReady)
            .padding(.horizontal, 8)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
    }
}
