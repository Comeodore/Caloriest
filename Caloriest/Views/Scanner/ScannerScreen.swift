import SwiftUI

struct ScannerScreen<Detected, Card: View>: View {

    let engine: BarcodeScanEngine<Detected>
    let onBack: () -> Void
    let onSearchOnline: () -> Void
    let onCreateProduct: (ProductPrefill) -> Void
    @ViewBuilder let card: (Detected) -> Card

    @State private var torchOn = false
    @State private var showsPreparing = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            staticBackdrop
            cameraLayer
            dimLayer
            overlayLayer
        }
        .background(Color.black)
        .environment(\.colorScheme, .dark)
        .toolbar(.hidden, for: .navigationBar)
        .task { await engine.start() }
        .task(id: isPreparing) { await updatePreparing() }
        .onDisappear {
            setTorch(false)
            Task { await engine.tearDown() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await engine.recheckPermissionFromForeground() }
            } else {
                setTorch(false)
            }
        }
        .onChange(of: cameraMounted) { _, mounted in
            if !mounted { setTorch(false) }
        }
        .onChange(of: incompleteProduct) { _, prefill in
            if let prefill { onCreateProduct(prefill) }
        }
        .sensoryFeedback(trigger: isDetected) { _, detected in
            detected ? .success : nil
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.backdropFade), value: stageOrder)
    }

    private var stageOrder: Int {
        switch engine.stage {
        case .checkingPermission: 0
        case .denied: 1
        case .unsupported: 2
        case .scanning: 3
        case .looking: 4
        case .detected: 5
        case .notFound: 6
        case .error: 7
        case .incomplete: 8
        }
    }

    private var isPreparing: Bool {
        if case .checkingPermission = engine.stage { return true }
        return false
    }

    private var isScanning: Bool {
        if case .scanning = engine.stage { return true }
        return false
    }

    private var isDetected: Bool {
        if case .detected = engine.stage { return true }
        return false
    }

    private var incompleteProduct: ProductPrefill? {
        if case let .incomplete(prefill) = engine.stage { return prefill }
        return nil
    }

    private var cameraMounted: Bool {
        switch engine.stage {
        case .scanning, .looking, .detected, .notFound, .incomplete: true
        case .checkingPermission, .denied, .unsupported, .error: false
        }
    }

    private var isActiveScanStage: Bool {
        switch engine.stage {
        case .scanning, .looking: true
        default: false
        }
    }

    @ViewBuilder
    private var cameraLayer: some View {
        if cameraMounted {
            BarcodeScannerView(
                isScanning: isScanning,
                onBarcode: { @MainActor @Sendable [engine] in engine.handleBarcode($0) },
                onScannerFailure: { @MainActor @Sendable [engine] in engine.cameraFailed() }
            )
            .ignoresSafeArea()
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
        CenteredTitleLayout(gap: 8) {
            ScannerChromeButton(action: onBack) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .medium))
                    Text("Back")
                        .font(AppFont.rowTitle)
                }
            }
            Text("Scan barcode")
                .font(AppFont.rowTitle)
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            ZStack {
                if isActiveScanStage || torchOn, ScannerTorch.isAvailable {
                    ScannerChromeButton(action: { setTorch(!torchOn) }) {
                        Image(systemName: torchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                            .font(.system(size: 17, weight: .medium))
                            .frame(width: 20)
                    }
                    .transition(.opacity)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 12)
        .padding(.top, 14)
    }

    @ViewBuilder
    private var centerContent: some View {
        switch engine.stage {
        case .scanning, .looking:
            ScannerCornersOverlay()
                .offset(y: -40)
        case .checkingPermission:
            if showsPreparing {
                progress("Preparing camera…")
                    .transition(.opacity)
            }
        case .incomplete:
            EmptyView()
        case let .detected(product):
            card(product)
                .padding(.horizontal, 16)
                .transition(.opacity)
        case .denied:
            ScannerPanel(
                icon: "video.slash.fill",
                title: "Camera access is off",
                message: Text("Turn it on in Settings to scan barcodes.")
            ) {
                Button("Open Settings", action: openSettings).buttonStyle(.main)
                Button("Search online", action: onSearchOnline).buttonStyle(.secondary)
                createProductButton
            }
        case .unsupported:
            ScannerPanel(
                icon: "barcode.viewfinder",
                title: "Scanning isn't available on this device",
                message: Text("Find the product by name, or create it yourself.")
            ) {
                Button("Search online", action: onSearchOnline).buttonStyle(.main)
                createProductButton
            }
        case .notFound:
            ScannerPanel(
                icon: "barcode.viewfinder",
                title: "This product isn't in the database yet",
                message: Text("Create it once, and the next scan will find it.")
            ) {
                Button("Create product", action: createProduct).buttonStyle(.main)
                Button("Search online", action: onSearchOnline).buttonStyle(.secondary)
                scanAgainButton
            }
        case let .error(message):
            ScannerPanel(
                icon: "exclamationmark.triangle.fill",
                tint: AppColor.accentWarn,
                title: "That didn't work",
                message: Text(message)
            ) {
                Button("Try again") { Task { await engine.retry() } }.buttonStyle(.main)
                createProductButton
                scanAgainButton
            }
        }
    }

    @ViewBuilder
    private var bottomContent: some View {
        Group {
            switch engine.stage {
            case .scanning:
                hint("Point the camera at the barcode")
            case .looking:
                progress("Looking it up…")
            default:
                Color.clear.frame(height: 1)
            }
        }
        .padding(.bottom, 60)
    }

    private var createProductButton: some View {
        Button("Create product", action: createProduct).buttonStyle(.secondary)
    }

    private var scanAgainButton: some View {
        Button("Scan again") { Task { await engine.resumeScanning() } }.buttonStyle(.secondary)
    }

    private func hint(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(AppFont.chipLabel)
            .foregroundStyle(Color.white.opacity(0.75))
    }

    private func progress(_ text: LocalizedStringKey) -> some View {
        VStack(spacing: 8) {
            ProgressView()
                .progressViewStyle(.circular)
                .tint(.white)
            hint(text)
        }
    }

    private func updatePreparing() async {
        guard isPreparing else {
            showsPreparing = false
            return
        }
        try? await Task.sleep(for: .seconds(AppMotion.Duration.searchDebounce))
        guard !Task.isCancelled else { return }
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.backdropFade)) {
            showsPreparing = true
        }
    }

    private func setTorch(_ on: Bool) {
        guard on != torchOn else { return }
        torchOn = ScannerTorch.set(on)
    }

    private func createProduct() {
        onCreateProduct(ProductPrefill(barcode: engine.barcode))
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}
