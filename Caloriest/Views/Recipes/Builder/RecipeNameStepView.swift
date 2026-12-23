import OSLog
import PhotosUI
import SwiftUI
import UIKit

struct RecipeNameStepView: View {

    private static let descriptionPrompt = String(localized: "Steps, tips, anything worth keeping")
    private static let logger: Logger = .caloriest(.recipe)

    @Bindable var draft: RecipeDraftViewModel
    let onClose: () -> Void
    let onNext: () -> Void

    @State private var showDiscardAlert = false
    @State private var showPhotoDialog = false
    @State private var showCamera = false
    @State private var showLibrary = false
    @State private var libraryItem: PhotosPickerItem?
    @State private var nameFocused = false
    @State private var hint: FormHint?
    @FocusState private var descriptionFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(
                title: draft.isEditing ? String(localized: "Edit recipe") : String(localized: "New recipe"),
                leading: .cancel(onTap: handleCancel),
                ctaTitle: String(localized: "Next"),
                ctaProblem: draft.canProceedFromName ? nil : String(localized: "Give the recipe a name"),
                topPadding: SheetHeader.recipeTopPadding,
                onCta: handleNext,
                onBlockedCta: { nameFocused = true }
            )
            RecipeStepProgress(step: 1)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    RecipeFieldLabel(String(localized: "Recipe name"))
                    nameCard
                    RecipeFieldLabel(String(localized: "Description · optional"))
                        .padding(.top, 22)
                    descriptionCard
                    RecipeFieldLabel(String(localized: "Photo · optional"))
                        .padding(.top, 22)
                    photoCard
                    liquidSection
                        .padding(.top, 22)
                    liquidFooter
                }
                .padding(.horizontal, 16)
                .padding(.top, RecipeStepProgress.gapBelow)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .formBottomBar(isShown: nameFocused || descriptionFocused) { KeyboardBar(isTyping: true) }
        }
        .background(KeyboardDismissLayer(backdrop: OnbBackground()))
        .hintToast($hint, over: .recipeHeader)
        .focusAfterPush { nameFocused = true }
        .toolbar(.hidden, for: .navigationBar)
        .photosPicker(isPresented: $showLibrary, selection: $libraryItem, matching: .images)
        .fullScreenCover(isPresented: $showCamera) {
            CameraPhotoPicker(onCapture: handleCapture, onDismiss: dismissCamera)
                .ignoresSafeArea()
        }
        .onChange(of: draft.canProceedFromName) { _, _ in
            hint = nil
        }
        .onChange(of: libraryItem) { _, item in
            handleLibraryPick(item)
        }
        .discardAlert(
            draft.isEditing ? "Discard your changes?" : "Discard this recipe?",
            message: draft.isEditing ? "The recipe stays as it was." : "What you entered will be lost.",
            isPresented: $showDiscardAlert,
            onDiscard: handleDiscard
        )
    }

    private var nameCard: some View {
        GlassSurface(radius: Radius.recipeListCard, padding: 0) {
            HStack(spacing: 11) {
                QuickAddNameField(
                    text: $draft.name,
                    placeholder: String(localized: "e.g. Flat white"),
                    isFocused: $nameFocused,
                    maxLength: RecipeDraftViewModel.nameMaxLength,
                    onReturn: handleReturn
                )
                .frame(maxWidth: .infinity)
                Text("\(draft.name.count)/\(RecipeDraftViewModel.nameMaxLength)")
                    .font(.system(size: 11.5).monospacedDigit())
                    .foregroundStyle(AppColor.textTertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
    }

    private var descriptionCard: some View {
        GlassSurface(radius: Radius.recipeListCard, padding: 0) {
            descriptionField
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
        }
    }

    private var descriptionField: some View {
        TextField("", text: descriptionBinding, axis: .vertical)
            .lineLimit(1...8)
            .font(AppFont.body)
            .tint(AppColor.accentSystem)
            .foregroundStyle(AppColor.textPrimary)
            .textInputAutocapitalization(.sentences)
            .focused($descriptionFocused)
            .overlay(alignment: .topLeading) {
                descriptionPlaceholder
            }
    }

    @ViewBuilder
    private var descriptionPlaceholder: some View {
        if draft.descriptionText.isEmpty {
            Text(Self.descriptionPrompt)
                .font(AppFont.body)
                .foregroundStyle(AppColor.textTertiary)
                .allowsHitTesting(false)
        }
    }

    private var photoCard: some View {
        GlassSurface(radius: Radius.recipeListCard, padding: 0) {
            RecipePhotoRow(photo: draft.photo, onTap: handlePhotoTap)
                .confirmationDialog("Recipe photo", isPresented: $showPhotoDialog, titleVisibility: .hidden) {
                    photoDialogActions
                }
        }
    }

    @ViewBuilder
    private var photoDialogActions: some View {
        if draft.photo.isFailed {
            Button("Try Again") {
                draft.retryPhotoUpload()
            }
        }
        if CameraPhotoPicker.isAvailable {
            Button("Take Photo") {
                showCamera = true
            }
        }
        Button("Choose from Library") {
            showLibrary = true
        }
        if draft.photo.hasPhoto {
            Button("Remove Photo", role: .destructive) {
                draft.removePhoto()
            }
        }
    }

    private var liquidSection: some View {
        GlassSurface(radius: Radius.recipeListCard, padding: 0) {
            HStack(spacing: 11) {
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
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
        }
    }

    private var liquidFooter: some View {
        Text("A liquid recipe — like a latte or a soup — shows ml wherever its quantity appears.")
            .font(.system(size: 12.5))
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
                draft.isLiquid = newValue
            }
        )
    }

    private var descriptionBinding: Binding<String> {
        Binding(
            get: { draft.descriptionText },
            set: { newValue in
                draft.setDescriptionText(newValue)
            }
        )
    }

    private func handleReturn() {
        guard draft.canProceedFromName else { return }
        handleNext()
    }

    private func handleNext() {
        Keyboard.dismiss()
        onNext()
    }

    private func handlePhotoTap() {
        Keyboard.dismiss()
        showPhotoDialog = true
    }

    private func handleCapture(_ image: UIImage) {
        showCamera = false
        draft.setPhoto(image)
    }

    private func dismissCamera() {
        showCamera = false
    }

    private func handleLibraryPick(_ item: PhotosPickerItem?) {
        guard let item else { return }
        Task { @MainActor in
            defer { libraryItem = nil }
            let data = try? await item.loadTransferable(type: Data.self)
            guard let data, let image = UIImage(data: data) else {
                Self.logger.error("[Recipe] nameStep.libraryPick could not load image data")
                return
            }
            draft.setPhoto(image)
        }
    }

    private func handleCancel() {
        if draft.isDirty {
            Keyboard.dismiss()
            showDiscardAlert = true
            return
        }
        Keyboard.dismiss()
        handleDiscard()
    }

    private func handleDiscard() {
        draft.discard()
        onClose()
    }
}
