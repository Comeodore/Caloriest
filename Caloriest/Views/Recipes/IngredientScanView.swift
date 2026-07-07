import CaloriestShared
import OSLog
import SwiftUI

struct IngredientScanView: View {

    private static let logger: Logger = .caloriest(.ingredients)

    let uid: String
    let onBack: () -> Void
    let onPick: (Ingredient) -> Void

    @State private var vm: IngredientScanViewModel
    @Environment(\.scenePhase) private var scenePhase

    init(uid: String, onBack: @escaping () -> Void, onPick: @escaping (Ingredient) -> Void) {
        self.uid = uid
        self.onBack = onBack
        self.onPick = onPick
        self._vm = State(initialValue: IngredientScanViewModel(uid: uid))
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            staticBackdrop
            cameraLayer
            dimLayer
            overlayLayer
        }
        .background(Color.black)
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Recipes.Scan.view)
        .task {
            Self.logger.info("[Ingredients] IngredientScanView.appear")
            try? await Task.sleep(for: .milliseconds(320))
            guard !Task.isCancelled else { return }
            await vm.start()
        }
        .onDisappear {
            Self.logger.info("[Ingredients] IngredientScanView.disappear")
            Task { await vm.tearDown() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await vm.recheckPermissionFromForeground() }
            }
        }
        .sensoryFeedback(trigger: lookingBarcodeTrigger) { _, newValue in
            newValue.isEmpty ? nil : .success
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.backdropFade), value: stageOrder)
    }

    private var lookingBarcodeTrigger: String {
        switch vm.stage {
        case let .looking(barcode):
            barcode
        default:
            ""
        }
    }

    private var stageOrder: Int {
        switch vm.stage {
        case .checkingPermission: 0
        case .denied: 1
        case .unsupported: 2
        case .scanning: 3
        case .looking: 4
        case .detected: 5
        case .notFound: 6
        case .error: 7
        }
    }

    @ViewBuilder
    private var cameraLayer: some View {
        if cameraMounted {
            BarcodeScannerView(
                onBarcode: { @MainActor @Sendable [vm] barcode in
                    vm.handleBarcode(barcode)
                },
                onScannerError: { @MainActor @Sendable message in
                    Self.logger.warning("[Ingredients] scanner runtime error: \(message, privacy: .public)")
                }
            )
            .ignoresSafeArea()
            .accessibilityIdentifier(AccessibilityID.Recipes.Scan.viewfinder)
        }
    }

    private var cameraMounted: Bool {
        switch vm.stage {
        case .scanning, .looking, .detected, .notFound:
            true
        default:
            false
        }
    }

    @ViewBuilder
    private var dimLayer: some View {
        if cameraMounted, !isActiveScanStage {
            Color.black.opacity(0.7)
                .ignoresSafeArea()
                .transition(.opacity)
        }
    }

    private var isActiveScanStage: Bool {
        switch vm.stage {
        case .scanning, .looking:
            true
        default:
            false
        }
    }

    @ViewBuilder
    private var staticBackdrop: some View {
        if !cameraMounted {
            ScanBackdrop()
                .ignoresSafeArea()
                .transition(.opacity)
        }
    }

    private var overlayLayer: some View {
        VStack(spacing: 0) {
            topChrome
            Spacer(minLength: 0)
            centerContent
            Spacer(minLength: 0)
            bottomContent
        }
    }

    private var topChrome: some View {
        ZStack {
            Text("Scan barcode")
                .font(AppFont.rowTitle)
                .foregroundStyle(.white)

            HStack {
                Button {
                    handleBackTap()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(.white)
                        Text("Back")
                            .font(AppFont.rowTitle)
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(
                        Capsule(style: .continuous)
                            .fill(.ultraThinMaterial)
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(0.08))
                    )
                }
                .buttonStyle(.plain)

                Spacer()
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 18)
    }

    @ViewBuilder
    private var centerContent: some View {
        switch vm.stage {
        case .scanning, .looking:
            IngredientScannerCornersOverlay()
                .offset(y: -40)
        case let .detected(ingredient):
            detectedCard(ingredient: ingredient)
                .padding(.horizontal, 16)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
        case .checkingPermission:
            checkingCenter
        case .denied:
            permissionDeniedCenter
        case .unsupported:
            unsupportedCenter
        case let .notFound(barcode):
            notFoundCenter(barcode: barcode)
                .padding(.horizontal, 16)
        case let .error(message):
            errorCenter(message: message)
                .padding(.horizontal, 16)
        }
    }

    @ViewBuilder
    private var bottomContent: some View {
        switch vm.stage {
        case .scanning:
            hintText("Point the camera at the barcode")
                .padding(.bottom, 60)
        case let .looking(barcode):
            lookingHint(barcode: barcode)
                .padding(.bottom, 60)
        default:
            Color.clear.frame(height: 60)
        }
    }

    private func detectedCard(ingredient: Ingredient) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            detectedHeader(ingredient: ingredient)
            detectedActions(ingredient: ingredient)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .fill(Color.black.opacity(0.55))
        )
        .background(
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Recipes.Scan.detectedCard)
    }

    private func detectedHeader(ingredient: Ingredient) -> some View {
        HStack(spacing: 12) {
            RecipeEmojiChip(emoji: ingredient.emoji, size: 56, radius: 14)
            VStack(alignment: .leading, spacing: 2) {
                Text("Detected · \(detectedBarcodeLabel(ingredient: ingredient))")
                    .font(AppFont.eyebrow)
                    .kerning(0.5)
                    .foregroundStyle(AppColor.accentCarbs)
                    .textCase(.uppercase)
                Text(ingredient.name)
                    .font(AppFont.headline)
                    .kerning(-0.43)
                    .foregroundStyle(.white)
                    .lineLimit(2)
                Text(detectedSubline(ingredient: ingredient))
                    .font(AppFont.footnote)
                    .foregroundStyle(Color.white.opacity(0.7))
            }
            Spacer(minLength: 0)
        }
    }

    private func detectedActions(ingredient: Ingredient) -> some View {
        HStack(spacing: 8) {
            Button {
                handleScanAgain()
            } label: {
                Text("Scan again")
                    .font(AppFont.rowTitle)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .frame(minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.white.opacity(0.12))
                    )
            }
            .buttonStyle(.plain)
            .fixedSize(horizontal: true, vertical: false)
            .accessibilityIdentifier(AccessibilityID.Recipes.Scan.scanAgainButton)
            Button {
                handleAddToRecipe(ingredient: ingredient)
            } label: {
                Text("Add to list")
                    .font(AppFont.rowTitle)
                    .foregroundStyle(AppColor.textOnAccent)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(AppColor.accentCta)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(AccessibilityID.Recipes.Scan.addToRecipeButton)
        }
    }

    private func detectedBarcodeLabel(ingredient: Ingredient) -> String {
        ingredient.barcode?.trimmedNonEmpty ?? "Scanned"
    }

    private func detectedSubline(ingredient: Ingredient) -> String {
        let kcal = KcalFormat.rounded(ingredient.per100g.kcal)
        let unit = MacroFormat.unitShort(isLiquid: ingredient.isLiquid ?? false)
        return "Per 100 \(unit) · \(kcal) kcal"
    }

    private func hintText(_ text: String) -> some View {
        Text(text)
            .font(AppFont.chipLabel)
            .foregroundStyle(Color.white.opacity(0.75))
    }

    private func lookingHint(barcode: String) -> some View {
        VStack(spacing: 6) {
            ProgressView()
                .progressViewStyle(.circular)
                .tint(.white)
            Text("Looking up \(barcode)…")
                .font(AppFont.chipLabel)
                .foregroundStyle(Color.white.opacity(0.75))
        }
    }

    private var checkingCenter: some View {
        VStack(spacing: 12) {
            ProgressView()
                .progressViewStyle(.circular)
                .tint(.white)
            Text("Preparing camera…")
                .font(AppFont.chipLabel)
                .foregroundStyle(Color.white.opacity(0.75))
        }
    }

    private var permissionDeniedCenter: some View {
        VStack(spacing: 16) {
            Text("Camera access is off")
                .font(AppFont.title3)
                .foregroundStyle(.white)
            Text("Enable camera access in Settings to scan barcodes.")
                .font(AppFont.secondaryNote)
                .foregroundStyle(Color.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            IngredientScanPrimaryButton(title: "Open Settings", fullWidth: false, action: handleOpenSettings)
                .accessibilityIdentifier(AccessibilityID.Recipes.Scan.openSettingsButton)
            searchInsteadLink
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Recipes.Scan.deniedState)
    }

    private var unsupportedCenter: some View {
        VStack(spacing: 16) {
            Text("Scanning isn't available on this device")
                .font(AppFont.scanStageTitle)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Text("Search the ingredient database by name instead.")
                .font(AppFont.secondaryNote)
                .foregroundStyle(Color.white.opacity(0.7))
                .multilineTextAlignment(.center)
            IngredientScanPrimaryButton(title: "Search by Name", fullWidth: false, action: handleSearchInstead)
                .accessibilityIdentifier(AccessibilityID.Recipes.Scan.searchInsteadButton)
        }
        .padding(.horizontal, 24)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Recipes.Scan.unsupportedState)
    }

    private func notFoundCenter(barcode: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "barcode.viewfinder")
                .font(.system(size: 36, weight: .medium))
                .foregroundStyle(.white.opacity(0.85))
            Text("Couldn't find \(barcode)")
                .font(AppFont.scanStageTitle)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Text("No ingredient for this code. Try different words in search, or scan another barcode.")
                .font(AppFont.secondaryNote)
                .foregroundStyle(Color.white.opacity(0.7))
                .multilineTextAlignment(.center)
            IngredientScanPrimaryButton(title: "Scan Again", fullWidth: true, action: handleScanAgain)
                .accessibilityIdentifier(AccessibilityID.Recipes.Scan.scanAgainButton)
            IngredientScanSecondaryButton(title: "Search by Name", action: handleSearchInstead)
                .accessibilityIdentifier(AccessibilityID.Recipes.Scan.searchInsteadButton)
        }
        .padding(.horizontal, 24)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Recipes.Scan.notFoundState)
    }

    private func errorCenter(message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 36))
                .foregroundStyle(AppColor.accentWarn)
            Text("Couldn't look that up")
                .font(AppFont.scanStageTitle)
                .foregroundStyle(.white)
            Text(message)
                .font(AppFont.secondaryNote)
                .foregroundStyle(Color.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            IngredientScanPrimaryButton(title: "Scan Again", fullWidth: true, action: handleScanAgain)
                .accessibilityIdentifier(AccessibilityID.Recipes.Scan.scanAgainButton)
            IngredientScanSecondaryButton(title: "Search by Name", action: handleSearchInstead)
                .accessibilityIdentifier(AccessibilityID.Recipes.Scan.searchInsteadButton)
        }
        .padding(.horizontal, 24)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Recipes.Scan.errorState)
    }

    private var searchInsteadLink: some View {
        Button {
            handleSearchInstead()
        } label: {
            Text("Search by name instead")
                .font(AppFont.chipLabel)
                .foregroundStyle(Color.white.opacity(0.75))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(AccessibilityID.Recipes.Scan.searchInsteadButton)
    }

    private func handleAddToRecipe(ingredient: Ingredient) {
        Self.logger.info("[Ingredients] IngredientScanView.addToRecipe name=\(ingredient.name, privacy: .public)")
        onPick(ingredient)
    }

    private func handleBackTap() {
        Self.logger.info("[Ingredients] IngredientScanView.back tap")
        onBack()
    }

    private func handleSearchInstead() {
        Self.logger.info("[Ingredients] IngredientScanView.searchInstead tap")
        onBack()
    }

    private func handleOpenSettings() {
        Self.logger.info("[Ingredients] IngredientScanView.openSettings tap")
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private func handleScanAgain() {
        Self.logger.info("[Ingredients] IngredientScanView.scanAgain tap")
        Task { await vm.resumeScanning() }
    }
}

private struct IngredientScanPrimaryButton: View {

    let title: String
    let fullWidth: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            label
                .background(
                    Capsule(style: .continuous)
                        .fill(AppColor.accentCta)
                )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var label: some View {
        if fullWidth {
            Text(title)
                .font(AppFont.rowTitle)
                .foregroundStyle(AppColor.textOnAccent)
                .frame(maxWidth: .infinity, minHeight: 50)
        } else {
            Text(title)
                .font(AppFont.rowTitle)
                .foregroundStyle(AppColor.textOnAccent)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
        }
    }
}

private struct IngredientScanSecondaryButton: View {

    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(AppFont.rowTitle)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.12))
                )
        }
        .buttonStyle(.plain)
    }
}

private struct IngredientScannerCornersOverlay: View {

    var body: some View {
        ZStack {
            corner(alignment: .topLeading, rotation: 0)
            corner(alignment: .topTrailing, rotation: 90)
            corner(alignment: .bottomTrailing, rotation: 180)
            corner(alignment: .bottomLeading, rotation: 270)
        }
        .frame(width: 270, height: 160)
    }

    private func corner(alignment: Alignment, rotation: Double) -> some View {
        IngredientScannerCornerShape()
            .stroke(Color.white, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            .frame(width: 26, height: 26)
            .rotationEffect(.degrees(rotation))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
    }
}

private struct IngredientScannerCornerShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let radius: CGFloat = 8
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addArc(
            tangent1End: CGPoint(x: rect.minX, y: rect.minY),
            tangent2End: CGPoint(x: rect.minX + radius, y: rect.minY),
            radius: radius
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        return path
    }
}
