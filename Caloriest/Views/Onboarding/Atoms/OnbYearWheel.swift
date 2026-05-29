import CaloriestShared
import OSLog
import SwiftUI

struct OnbYearWheel: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")
    private static let rowHeight: CGFloat = 44
    private static let visibleRows: Int = 5

    @Binding var value: Int
    let range: ClosedRange<Int>
    let onClose: () -> Void
    let onDone: () -> Void

    @State private var hovered: Int
    @State private var scrollPosition: Int?
    @State private var sheetVisible: Bool = false
    @State private var clickEnabled: Bool = false

    init(
        value: Binding<Int>,
        range: ClosedRange<Int>,
        onClose: @escaping () -> Void,
        onDone: @escaping () -> Void
    ) {
        self._value = value
        self.range = range
        self.onClose = onClose
        self.onDone = onDone
        self._hovered = State(initialValue: value.wrappedValue)
        self._scrollPosition = State(initialValue: nil)
    }

    private var years: [Int] {
        Array(range).reversed()
    }

    private var wheelHeight: CGFloat {
        Self.rowHeight * CGFloat(Self.visibleRows)
    }

    private var verticalPad: CGFloat {
        CGFloat(Self.visibleRows - 1) / 2 * Self.rowHeight
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            backdrop
            sheet
        }
        .ignoresSafeArea()
        .onAppear(perform: handleAppear)
        .onDisappear { Self.logger.info("[Onb] Onb.yearWheel.disappear final=\(hovered, privacy: .public)") }
        .sensoryFeedback(trigger: hovered) { _, _ in clickEnabled ? .selection : nil }
    }

    private var backdrop: some View {
        ZStack {
            OnbBackdropBlurView(fractionComplete: 0.24)
            Rectangle()
                .fill(AppColor.Onb.yearWheelBackdropDim)
        }
        .opacity(sheetVisible ? 1 : 0)
        .animation(AppMotion.ease(duration: AppMotion.Duration.backdropFade), value: sheetVisible)
        .contentShape(Rectangle())
        .onTapGesture(perform: handleCancel)
    }

    private var sheet: some View {
        VStack(spacing: 0) {
            grabber
                .padding(.top, 10)
                .padding(.bottom, 14)

            header
                .padding(.horizontal, 22)
                .padding(.bottom, 14)

            wheel
                .padding(.bottom, 18)
        }
        .frame(maxWidth: .infinity)
        .background(sheetBackground)
        .clipShape(SheetTopShape())
        .shadow(color: Color.black.opacity(0.30), radius: 60, x: 0, y: -20)
        .offset(y: sheetVisible ? 0 : 24)
        .opacity(sheetVisible ? 1 : 0)
        .animation(
            sheetVisible
                ? AppMotion.standard(duration: AppMotion.Duration.onbSheetIn)
                : AppMotion.standard(duration: AppMotion.Duration.onbSheetOut),
            value: sheetVisible
        )
    }

    private var sheetBackground: some View {
        ZStack {
            AppColor.Onb.bg
            SheetTopShape()
                .stroke(AppColor.Onb.border, lineWidth: 1)
                .offset(x: 1, y: 1)
        }
    }

    private var grabber: some View {
        Capsule()
            .fill(AppColor.Onb.tintStrong)
            .frame(width: 38, height: 5)
    }

    private var header: some View {
        HStack {
            Button(action: handleCancel) {
                Text("Cancel")
                    .font(.system(size: 15, weight: .medium))
                    .tracking(-0.24)
                    .foregroundStyle(AppColor.Onb.textSec)
                    .padding(4)
            }
            .buttonStyle(.plain)

            Spacer()

            Text("Year you were born")
                .font(.system(size: 13, weight: .semibold))
                .tracking(-0.08)
                .foregroundStyle(AppColor.Onb.text)

            Spacer()

            Button(action: handleDone) {
                Text("Done")
                    .font(.system(size: 15, weight: .semibold))
                    .tracking(-0.24)
                    .foregroundStyle(AppColor.Onb.accent)
                    .padding(4)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(AccessibilityID.Onboarding.About.yearWheelDoneButton)
        }
    }

    private var wheel: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(AppColor.Onb.tint)
                .frame(height: Self.rowHeight)
                .padding(.horizontal, 16)
                .allowsHitTesting(false)

            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    LazyVStack(spacing: 0) {
                        ForEach(years, id: \.self) { year in
                            OnbYearWheelRow(
                                year: year,
                                isCenter: year == hovered,
                                rowHeight: Self.rowHeight
                            ) {
                                handleRowTap(year)
                            }
                            .id(year)
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.vertical, verticalPad, for: .scrollContent)
                .scrollIndicators(.hidden)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $scrollPosition, anchor: .center)
                .task {
                    if UITestEnvironment.shouldDisableAnimations {
                        var txn = Transaction()
                        txn.disablesAnimations = true
                        withTransaction(txn) { proxy.scrollTo(value, anchor: .center) }
                        clickEnabled = true
                        return
                    }
                    try? await Task.sleep(for: .milliseconds(50))
                    proxy.scrollTo(value, anchor: .center)
                    try? await Task.sleep(for: .milliseconds(450))
                    clickEnabled = true
                }
                .onChange(of: scrollPosition) { _, newValue in
                    if let newValue, newValue != hovered {
                        hovered = newValue
                    }
                }
            }
            .frame(height: wheelHeight)
            .mask(wheelFadeMask)
        }
    }

    private var wheelFadeMask: some View {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0.0),
                .init(color: .black, location: 0.22),
                .init(color: .black, location: 0.78),
                .init(color: .clear, location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private func handleAppear() {
        Self.logger.info("[Onb] Onb.yearWheel.appear initial=\(value, privacy: .public)")
        hovered = value
        withAnimation { sheetVisible = true }
    }

    private func handleCancel() {
        Self.logger.info("[Onb] Onb.yearWheel.cancel hovered=\(hovered, privacy: .public)")
        sheetVisible = false
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(240))
            onClose()
        }
    }

    private func handleDone() {
        Self.logger.info("[Onb] Onb.yearWheel.done selected=\(hovered, privacy: .public)")
        value = hovered
        sheetVisible = false
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(240))
            onDone()
        }
    }

    private func handleRowTap(_ year: Int) {
        Self.logger.info("[Onb] Onb.yearWheel.rowTap year=\(year, privacy: .public)")
        hovered = year
        value = year
        sheetVisible = false
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(240))
            onDone()
        }
    }
}

private struct OnbYearWheelRow: View {

    let year: Int

    let isCenter: Bool

    let rowHeight: CGFloat

    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text(String(year))
                .font(.system(
                    size: isCenter ? 28 : 22,
                    weight: isCenter ? .bold : .medium,
                    design: .rounded
                ))
                .monospacedDigit()
                .tracking(-0.4)
                .foregroundStyle(isCenter ? AppColor.Onb.text : AppColor.Onb.textSec)
                .opacity(isCenter ? 1.0 : 0.85)
                .frame(maxWidth: .infinity)
                .frame(height: rowHeight)
                .contentShape(Rectangle())
                .animation(AppMotion.ease(duration: 0.16), value: isCenter)
        }
        .buttonStyle(.plain)
    }
}

private struct SheetTopShape: Shape {

    func path(in rect: CGRect) -> Path {
        Path(
            roundedRect: rect,
            cornerRadii: RectangleCornerRadii(
                topLeading: Radius.sheet,
                bottomLeading: 0,
                bottomTrailing: 0,
                topTrailing: Radius.sheet
            )
        )
    }
}
