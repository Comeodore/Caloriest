import SwiftUI

struct SheetHeader: View {

    enum LeadingControl {
        case cancel(onTap: () -> Void)
        case back(onTap: () -> Void)
    }

    let title: String
    let leading: LeadingControl
    var ctaTitle: String?
    var ctaEnabled: Bool = false
    var animatesCtaColor: Bool = false
    var topPadding: CGFloat = 14
    var onCta: () -> Void = {}

    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                leadingButton
                Spacer()
                trailingControl
            }
            Text(title)
                .font(AppFont.headline)
                .kerning(-0.43)
                .foregroundStyle(AppColor.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
                .padding(.horizontal, 80)
        }
        .frame(height: 44)
        .padding(.horizontal, 8)
        .padding(.top, topPadding)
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
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancel")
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
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back")
        }
    }

    @ViewBuilder
    private var trailingControl: some View {
        if let ctaTitle {
            Button {
                guard ctaEnabled else { return }
                onCta()
            } label: {
                ctaLabel(ctaTitle)
            }
            .buttonStyle(.plain)
            .disabled(!ctaEnabled)
            .accessibilityLabel(ctaTitle)
        } else {
            Color.clear
                .frame(width: 60, height: 44)
        }
    }

    @ViewBuilder
    private func ctaLabel(_ title: String) -> some View {
        let base = Text(title)
            .font(AppFont.headline)
            .foregroundStyle(ctaEnabled ? AppColor.textLink : AppColor.textTertiary)
        Group {
            if animatesCtaColor {
                base.animation(AppMotion.ease(duration: AppMotion.Duration.recipeCtaColor), value: ctaEnabled)
            } else {
                base
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }
}
