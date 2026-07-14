import OSLog
import SwiftUI

struct ScanView: View {

    private static let logger: Logger = .caloriest(.scan)

    let meal: Meal
    let uid: String
    @Binding var route: [AddSheetRoute]
    let onAdd: (CartItem) -> Void

    @State private var vm: ScanViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    init(meal: Meal, uid: String, route: Binding<[AddSheetRoute]>, onAdd: @escaping (CartItem) -> Void) {
        self.meal = meal
        self.uid = uid
        self._route = route
        self.onAdd = onAdd
        self._vm = State(initialValue: ScanViewModel(uid: uid))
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
        .task {
            try? await Task.sleep(for: .seconds(AppMotion.Duration.scannerWarmup))
            await vm.start()
        }
        .onDisappear {
            Task { await vm.tearDown() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await vm.recheckPermissionFromForeground() }
            }
        }
        .sensoryFeedback(.success, trigger: lookingBarcodeTrigger)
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
                    Self.logger.warning("[Scan] scanner runtime error: \(message, privacy: .public)")
                }
            )
            .ignoresSafeArea()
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

    @ViewBuilder
    private var centerContent: some View {
        switch vm.stage {
        case .scanning, .looking:
            ScannerCornersOverlay()
                .offset(y: -40)
        case .checkingPermission:
            checkingCenter
        case .denied:
            permissionDeniedCenter
        case .unsupported:
            unsupportedCenter
        case let .detected(food):
            detectedCard(food: food)
                .padding(.horizontal, 16)
                .transition(.opacity)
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
            hintText
                .padding(.bottom, 60)
        case let .looking(barcode):
            lookingHint(barcode: barcode)
                .padding(.bottom, 60)
        default:
            Color.clear.frame(height: 60)
        }
    }

    private var topChrome: some View {
        ZStack {
            Text("Scan Barcode")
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

    private var hintText: some View {
        Text("Align barcode within the frame")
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

    private func detectedCard(food: SelectedFood) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            detectedHeader(food: food)
            if hasMacros(food) {
                HairlineSeparator(color: Color.white.opacity(0.12))
                detectedMacros(food: food)
            }
            detectedActions(food: food)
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
    }

    private func detectedHeader(food: SelectedFood) -> some View {
        HStack(spacing: 12) {
            FoodEmojiChip(
                imageURL: food.imageURL,
                emoji: food.emoji,
                size: 56,
                radius: 14,
                imageLoadingFill: AppColor.photoChipBackground
            )
            VStack(alignment: .leading, spacing: 2) {
                Text("Detected · \(detectedBarcodeLabel)")
                    .font(AppFont.eyebrow)
                    .kerning(0.5)
                    .foregroundStyle(AppColor.accentCarbs)
                    .textCase(.uppercase)
                Text(food.name)
                    .font(AppFont.headline)
                    .kerning(-0.43)
                    .foregroundStyle(.white)
                    .lineLimit(2)
                Text(detectedSubline(food: food))
                    .font(AppFont.footnote)
                    .foregroundStyle(Color.white.opacity(0.7))
            }
            Spacer(minLength: 0)
        }
    }

    private func detectedActions(food: SelectedFood) -> some View {
        HStack(spacing: 8) {
            Button {
                handleCancelDetected()
            } label: {
                Text("Cancel")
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
            Button {
                handleLogToDiary(food: food)
            } label: {
                Text("Add")
                    .font(AppFont.rowTitle)
                    .foregroundStyle(AppColor.textOnAccent)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(AppColor.accentCta)
                    )
            }
            .buttonStyle(.plain)
        }
    }

    private var detectedBarcodeLabel: String {
        switch vm.stage {
        case let .detected(food):
            switch food.provenance {
            case let .remote(_, barcode):
                barcode ?? "Scanned"
            case .ownLibrary:
                vm.lastScannedBarcode ?? "Scanned"
            case .custom:
                "Scanned"
            }
        default:
            ""
        }
    }

    private func hasMacros(_ food: SelectedFood) -> Bool {
        (food.per100g.p + food.per100g.f + food.per100g.c) > 0
    }

    private func detectedMacros(food: SelectedFood) -> some View {
        let factor = (food.defaultServingG ?? 100) / 100.0
        return HStack(spacing: 0) {
            macroColumn(tint: AppColor.accentProtein, label: "Protein", value: food.per100g.p * factor)
            macroColumn(tint: AppColor.accentFat, label: "Fat", value: food.per100g.f * factor)
            macroColumn(tint: AppColor.accentCarbs, label: "Carbs", value: food.per100g.c * factor)
        }
    }

    private func macroColumn(tint: Color, label: String, value: Double) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 6) {
                Circle()
                    .fill(tint)
                    .frame(width: 8, height: 8)
                Text(label)
                    .font(AppFont.footnote)
                    .foregroundStyle(Color.white.opacity(0.7))
            }
            Text("\(MacroFormat.grams(value)) g")
                .font(.system(size: 15, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity)
    }

    private func detectedSubline(food: SelectedFood) -> String {
        let serving = food.defaultServingG ?? 100
        let factor = serving / 100.0
        let kcal = KcalFormat.rounded(food.per100g.kcal * factor)
        let servingLabel = MacroFormat.grams(serving)
        return "\(servingLabel) g · \(kcal) kcal"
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
            ScanPrimaryButton(title: "Open Settings", fullWidth: false, action: handleOpenSettings)
            Button {
                handleQuickAddFallback()
            } label: {
                Text("Add manually instead")
                    .font(AppFont.chipLabel)
                    .foregroundStyle(Color.white.opacity(0.75))
            }
            .buttonStyle(.plain)
        }
    }

    private var unsupportedCenter: some View {
        VStack(spacing: 16) {
            Text("Scanning isn't available on this device")
                .font(AppFont.scanStageTitle)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Text("Add it manually to log this food.")
                .font(AppFont.secondaryNote)
                .foregroundStyle(Color.white.opacity(0.7))
            ScanPrimaryButton(title: "Add Manually", fullWidth: false, action: handleQuickAddFallback)
        }
        .padding(.horizontal, 24)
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
            Text("No entry for this code. Add it manually to log it.")
                .font(AppFont.secondaryNote)
                .foregroundStyle(Color.white.opacity(0.7))
                .multilineTextAlignment(.center)
            ScanPrimaryButton(title: "Add Manually", fullWidth: true, action: handleQuickAddFallback)
            ScanSecondaryButton(title: "Search Online", action: handleSearchOnlineFallback)
            ScanSecondaryButton(title: "Scan Again", action: handleScanAgain)
        }
        .padding(.horizontal, 24)
    }

    private func errorCenter(message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 36))
                .foregroundStyle(AppColor.accentWarn)
            Text("Can't use this product")
                .font(AppFont.scanStageTitle)
                .foregroundStyle(.white)
            Text(message)
                .font(AppFont.secondaryNote)
                .foregroundStyle(Color.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            ScanPrimaryButton(title: "Add Manually", fullWidth: true, action: handleQuickAddFallback)
            ScanSecondaryButton(title: "Scan Again", action: handleScanAgain)
        }
        .padding(.horizontal, 24)
    }

    private func handleBackTap() {
        dismiss()
    }

    private func handleCancelDetected() {
        vm.cancelDetected()
    }

    private func handleLogToDiary(food: SelectedFood) {
        onAdd(.food(food))
        popToRoot()
    }

    private func popToRoot() {
        guard !route.isEmpty else {
            dismiss()
            return
        }
        route.removeLast()
    }

    private func handleOpenSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private func handleScanAgain() {
        Task { await vm.resumeScanning() }
    }

    private func handleQuickAddFallback() {
        replaceScanRoute(with: .custom(prefillName: nil))
    }

    private func handleSearchOnlineFallback() {
        replaceScanRoute(with: .searchDB(seed: ""))
    }

    private func replaceScanRoute(with destination: AddSheetRoute) {
        route.removeAll { route in
            if case .scan = route { return true }
            return false
        }
        route.append(destination)
    }
}
