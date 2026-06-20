import CaloriestShared
import OSLog
import SwiftUI
import UIKit

struct RecipeNameStepView: View {

    private static let logger: Logger = .caloriest(.recipe)
    private static let autoFocusAfterPushMs = 420

    @Bindable var draft: RecipeDraftViewModel
    let onClose: () -> Void
    let onNext: () -> Void

    @State private var showDiscardAlert = false
    @State private var nameFocused = false

    var body: some View {
        VStack(spacing: 0) {
            RecipeEditorHeader(
                title: draft.isEditing ? "Edit recipe" : "New recipe",
                leading: .cancel(onTap: handleCancel),
                ctaTitle: "Next",
                ctaIdentifier: AccessibilityID.Recipes.Builder.nameNextButton,
                ctaEnabled: draft.canProceedFromName,
                onCta: handleNext
            )
            RecipeStepProgress(step: 1)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    RecipeFieldLabel("Recipe name")
                    nameCard
                    liquidSection
                        .padding(.top, 14)
                    liquidFooter
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) {
                KeyboardDismissButton(visible: nameFocused, onTap: dismissKeyboard)
            }
        }
        .background(tapOutsideDismissLayer)
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Recipes.Builder.nameStep)
        .alert(draft.isEditing ? "Discard changes?" : "Discard new recipe?", isPresented: $showDiscardAlert) {
            Button(draft.isEditing ? "Keep editing" : "Keep creating", role: .cancel) {
                Self.logger.info("[Recipe] NameStep.discardAlert keepEditing")
            }
            Button("Discard", role: .destructive) {
                Self.logger.info("[Recipe] NameStep.discardAlert discard")
                onClose()
            }
        } message: {
            Text("Your changes won't be saved.")
        }
        .onAppear {
            Self.logger.info("[Recipe] NameStep.appear editing=\(draft.isEditing, privacy: .public)")
        }
        .onDisappear {
            Self.logger.info("[Recipe] NameStep.disappear")
        }
    }

    private var nameCard: some View {
        GlassSurface(radius: Radius.recipeListCard, padding: 0) {
            HStack(spacing: 9) {
                Image(systemName: "pencil")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(AppColor.textSecondary)
                QuickAddNameField(
                    text: $draft.name,
                    placeholder: "e.g. Flat white",
                    isFocused: $nameFocused,
                    maxLength: RecipeDraftViewModel.nameMaxLength,
                    accessibilityIdentifier: AccessibilityID.Recipes.Builder.nameField,
                    accessibilityLabel: "Recipe name",
                    focusOnAppear: true,
                    autoFocusDelayMs: Self.autoFocusAfterPushMs,
                    onReturn: handleReturn
                )
                .frame(maxWidth: .infinity)
                Text("\(draft.name.count)/\(RecipeDraftViewModel.nameMaxLength)")
                    .font(.system(size: 11.5, weight: .regular).monospacedDigit())
                    .foregroundStyle(AppColor.textTertiary)
                    .accessibilityIdentifier(AccessibilityID.Recipes.Builder.nameCounter)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
    }

    private var liquidSection: some View {
        GlassSurface(radius: Radius.recipeListCard, padding: 0) {
            HStack(spacing: 11) {
                RoundedRectangle(cornerRadius: Radius.recipeIconBadge, style: .continuous)
                    .fill(AppColor.accentSystem.opacity(0.16))
                    .frame(width: 30, height: 30)
                    .overlay(
                        Image(systemName: "drop.fill")
                            .font(.system(size: 17))
                            .foregroundStyle(AppColor.accentSystem)
                    )
                VStack(alignment: .leading, spacing: 1) {
                    Text("Liquid")
                        .font(AppFont.rowTitle)
                        .kerning(-0.24)
                        .foregroundStyle(AppColor.textPrimary)
                    Text("Measure this recipe in ml")
                        .font(AppFont.caption1)
                        .kerning(-0.05)
                        .foregroundStyle(AppColor.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Toggle("Liquid", isOn: liquidBinding)
                    .labelsHidden()
                    .tint(AppColor.accentSystem)
                    .accessibilityIdentifier(AccessibilityID.Recipes.Builder.liquidToggle)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
        }
    }

    private var liquidFooter: some View {
        Text("A liquid recipe — like a latte or a soup — shows ml wherever its quantity appears.")
            .font(.system(size: 12.5, weight: .regular))
            .kerning(-0.05)
            .foregroundStyle(AppColor.textTertiary)
            .lineSpacing(3)
            .padding(.horizontal, 16)
            .padding(.top, 8)
    }

    private var liquidBinding: Binding<Bool> {
        Binding(
            get: { draft.isLiquid },
            set: { newValue in
                Self.logger.info("[Recipe] NameStep.liquidToggle value=\(newValue, privacy: .public)")
                draft.isLiquid = newValue
            }
        )
    }

    private var tapOutsideDismissLayer: some View {
        OnbBackground()
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture {
                dismissKeyboard()
            }
    }

    private func handleReturn() {
        guard draft.canProceedFromName else { return }
        handleNext()
    }

    private func handleNext() {
        Self.logger.info("[Recipe] NameStep.next tap nameLength=\(draft.name.count, privacy: .public)")
        dismissKeyboard()
        onNext()
    }

    private func handleCancel() {
        if draft.isDirty {
            Self.logger.info("[Recipe] NameStep.cancel tap dirty=true → discard alert")
            dismissKeyboard()
            showDiscardAlert = true
            return
        }
        Self.logger.info("[Recipe] NameStep.cancel tap dirty=false → close")
        dismissKeyboard()
        onClose()
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }
}
