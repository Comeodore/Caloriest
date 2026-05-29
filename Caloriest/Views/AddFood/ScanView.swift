import CaloriestShared
import OSLog
import SwiftUI

struct ScanView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Scan")

    let meal: Meal
    let uid: String
    @Binding var route: [AddSheetRoute]

    @State private var vm: ScanViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    init(meal: Meal, uid: String, route: Binding<[AddSheetRoute]>) {
        self.meal = meal
        self.uid = uid
        self._route = route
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
            Self.logger.info("[Scan] ScanView.appear meal=\(meal.rawValue, privacy: .public)")
            try? await Task.sleep(for: .milliseconds(320))
            await vm.start()
        }
        .onDisappear {
            Self.logger.info("[Scan] ScanView.disappear")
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

    private var lookingBarcodeTrigger: String {
        switch vm.stage {
        case let .looking(barcode):
            barcode
        default:
            ""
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
            .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Scan.viewfinder)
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
                .transition(.opacity.combined(with: .move(edge: .bottom)))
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
                .font(.system(size: 15, weight: .semibold, design: .default))
                .foregroundStyle(.white)

            HStack {
                Button {
                    handleBackTap()
                } label: {
                    HStack(spacing: 4) {
                        ChevronLeftIcon(size: 16, color: .white)
                        Text("Back")
                            .font(.system(size: 15, weight: .semibold, design: .default))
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
            .font(.system(size: 13, weight: .medium, design: .default))
            .foregroundStyle(Color.white.opacity(0.75))
    }

    private func lookingHint(barcode: String) -> some View {
        VStack(spacing: 6) {
            ProgressView()
                .progressViewStyle(.circular)
                .tint(.white)
            Text("Looking up \(barcode)…")
                .font(.system(size: 13, weight: .medium, design: .default))
                .foregroundStyle(Color.white.opacity(0.75))
        }
    }

    private func detectedCard(food: SelectedFood) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            detectedHeader(food: food)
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
            Circle()
                .fill(Color.white.opacity(0.18))
                .frame(width: 48, height: 48)
                .overlay(
                    Text(initials(for: food.name))
                        .font(.system(size: 17, weight: .semibold, design: .default))
                        .foregroundStyle(.white)
                )
            VStack(alignment: .leading, spacing: 2) {
                Text("Detected · \(detectedBarcodeLabel)")
                    .font(.system(size: 11, weight: .semibold, design: .default))
                    .kerning(0.5)
                    .foregroundStyle(AppColor.accentCarbs)
                    .textCase(.uppercase)
                Text(food.name)
                    .font(.system(size: 17, weight: .semibold, design: .default))
                    .kerning(-0.43)
                    .foregroundStyle(.white)
                    .lineLimit(2)
                Text(detectedSubline(food: food))
                    .font(.system(size: 13, weight: .regular, design: .default))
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
                    .font(.system(size: 15, weight: .semibold, design: .default))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.white.opacity(0.12))
                    )
            }
            .buttonStyle(.plain)
            Button {
                handleLogToDiary(food: food)
            } label: {
                Text("Log to \(meal.displayName)")
                    .font(.system(size: 15, weight: .semibold, design: .default))
                    .foregroundStyle(AppColor.textOnAccent)
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(AppColor.accentSystem)
                    )
            }
            .buttonStyle(.plain)
            .layoutPriority(1)
        }
    }

    private var detectedBarcodeLabel: String {
        switch vm.stage {
        case let .detected(food):
            switch food.provenance {
            case let .openFoodFacts(barcode, _):
                barcode
            case let .ownLibrary(foodId):
                foodId
            }
        default:
            ""
        }
    }

    private func detectedSubline(food: SelectedFood) -> String {
        let serving = food.defaultServingG ?? 100
        let factor = serving / 100.0
        let kcal = Int((food.per100g.kcal * factor).rounded())
        let protein = Int((food.per100g.p * factor).rounded())
        let servingLabel = Int(serving.rounded())
        return "\(servingLabel) g · \(kcal) kcal · \(protein) g P"
    }

    private func initials(for name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard let first = trimmed.first else { return "?" }
        return String(first).uppercased()
    }

    private var checkingCenter: some View {
        VStack(spacing: 12) {
            ProgressView()
                .progressViewStyle(.circular)
                .tint(.white)
            Text("Preparing camera…")
                .font(.system(size: 13, weight: .medium, design: .default))
                .foregroundStyle(Color.white.opacity(0.75))
        }
    }

    private var permissionDeniedCenter: some View {
        VStack(spacing: 16) {
            Text("Camera access is off")
                .font(.system(size: 20, weight: .semibold, design: .default))
                .foregroundStyle(.white)
            Text("Enable camera access in Settings to scan barcodes.")
                .font(.system(size: 14, weight: .regular, design: .default))
                .foregroundStyle(Color.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            Button {
                handleOpenSettings()
            } label: {
                Text("Open Settings")
                    .font(.system(size: 15, weight: .semibold, design: .default))
                    .foregroundStyle(AppColor.textOnAccent)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(
                        Capsule(style: .continuous)
                            .fill(AppColor.accentSystem)
                    )
            }
            .buttonStyle(.plain)
            Button {
                handleQuickAddFallback()
            } label: {
                Text("Use Quick Add instead")
                    .font(.system(size: 13, weight: .medium, design: .default))
                    .foregroundStyle(Color.white.opacity(0.75))
            }
            .buttonStyle(.plain)
        }
        .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Scan.permissionDeniedState)
    }

    private var unsupportedCenter: some View {
        VStack(spacing: 16) {
            Text("Scanning isn't available on this device")
                .font(.system(size: 18, weight: .semibold, design: .default))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Text("Try Quick Add to log this food.")
                .font(.system(size: 14, weight: .regular, design: .default))
                .foregroundStyle(Color.white.opacity(0.7))
            Button {
                handleQuickAddFallback()
            } label: {
                Text("Use Quick Add")
                    .font(.system(size: 15, weight: .semibold, design: .default))
                    .foregroundStyle(AppColor.textOnAccent)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(
                        Capsule(style: .continuous)
                            .fill(AppColor.accentSystem)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 24)
        .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Scan.unsupportedState)
    }

    private func notFoundCenter(barcode: String) -> some View {
        VStack(spacing: 16) {
            BarcodeViewfinderIcon(size: 36, color: .white.opacity(0.85))
            Text("Couldn't find \(barcode)")
                .font(.system(size: 18, weight: .semibold, design: .default))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Text("Open Food Facts has no entry for this code. Add it manually to log it.")
                .font(.system(size: 14, weight: .regular, design: .default))
                .foregroundStyle(Color.white.opacity(0.7))
                .multilineTextAlignment(.center)
            Button {
                handleQuickAddFallback()
            } label: {
                Text("Add Manually")
                    .font(.system(size: 15, weight: .semibold, design: .default))
                    .foregroundStyle(AppColor.textOnAccent)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(
                        Capsule(style: .continuous)
                            .fill(AppColor.accentSystem)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Scan.notFoundAddManuallyButton)
            Button {
                handleScanAgain()
            } label: {
                Text("Scan Again")
                    .font(.system(size: 15, weight: .semibold, design: .default))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(0.12))
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 24)
        .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Scan.notFoundState)
    }

    private func errorCenter(message: String) -> some View {
        VStack(spacing: 16) {
            ExclamationTriangleIcon(size: 36, color: AppColor.accentWarn)
            Text("Can't use this product")
                .font(.system(size: 18, weight: .semibold, design: .default))
                .foregroundStyle(.white)
            Text(message)
                .font(.system(size: 14, weight: .regular, design: .default))
                .foregroundStyle(Color.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            Button {
                handleQuickAddFallback()
            } label: {
                Text("Add Manually")
                    .font(.system(size: 15, weight: .semibold, design: .default))
                    .foregroundStyle(AppColor.textOnAccent)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(
                        Capsule(style: .continuous)
                            .fill(AppColor.accentSystem)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Scan.errorAddManuallyButton)
            Button {
                handleScanAgain()
            } label: {
                Text("Scan Again")
                    .font(.system(size: 15, weight: .semibold, design: .default))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(0.12))
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 24)
        .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Scan.errorState)
    }

    private func handleBackTap() {
        Self.logger.info("[Scan] back tap")
        dismiss()
    }

    private func handleCancelDetected() {
        Self.logger.info("[Scan] cancel detected tap")
        vm.cancelDetected()
    }

    private func handleLogToDiary(food: SelectedFood) {
        Self.logger.info("[Scan] log to diary tap meal=\(meal.rawValue, privacy: .public)")
        route.append(.portion(food))
    }

    private func handleOpenSettings() {
        Self.logger.info("[Scan] openSettings tap")
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private func handleScanAgain() {
        Self.logger.info("[Scan] scan again tap")
        Task { await vm.resumeScanning() }
    }

    private func handleQuickAddFallback() {
        Self.logger.info("[Scan] quickAdd fallback tap")
        route.removeAll { route in
            if case .scan = route { return true }
            return false
        }
        route.append(.quickAdd)
    }
}

private struct ScannerCornersOverlay: View {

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
        ScannerCornerShape()
            .stroke(Color.white, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            .frame(width: 26, height: 26)
            .rotationEffect(.degrees(rotation))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
    }
}

private struct ScannerCornerShape: Shape {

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
