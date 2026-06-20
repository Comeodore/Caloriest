import CaloriestShared
import SwiftUI

struct RecipeEditorHeader: View {

    enum LeadingControl {
        case cancel(onTap: () -> Void)
        case back(onTap: () -> Void)
    }

    let title: String
    let leading: LeadingControl
    var ctaTitle: String?
    var ctaIdentifier: String?
    var ctaEnabled: Bool = false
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
        .padding(.top, 6)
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
            .accessibilityIdentifier(AccessibilityID.Recipes.Builder.cancelButton)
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
            .accessibilityIdentifier(AccessibilityID.Recipes.Builder.backButton)
        }
    }

    @ViewBuilder
    private var trailingControl: some View {
        if let ctaTitle {
            Button {
                guard ctaEnabled else { return }
                onCta()
            } label: {
                Text(ctaTitle)
                    .font(AppFont.headline)
                    .foregroundStyle(ctaEnabled ? AppColor.textLink : AppColor.textTertiary)
                    .animation(AppMotion.ease(duration: AppMotion.Duration.recipeCtaColor), value: ctaEnabled)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!ctaEnabled)
            .accessibilityLabel(ctaTitle)
            .accessibilityIdentifier(ctaIdentifier ?? "")
        } else {
            Color.clear
                .frame(width: 60, height: 44)
        }
    }
}
