import SwiftUI

private enum SegmentedMetrics {
    static let height: CGFloat = 36
    static let innerPadding: CGFloat = 2
    static let dividerHeight: CGFloat = 18
    static let dividerWidth: CGFloat = 1
}

struct SegmentedControl<Value: Equatable>: View {

    struct Segment: Identifiable {
        let value: Value
        let label: String

        var id: String {
            label
        }
    }

    let segments: [Segment]
    @Binding var selection: Value
    var labelKerning: CGFloat?
    var showsDividers: Bool
    var extraThumbShadow: Bool

    init(
        _ options: [(value: Value, label: String)],
        selection: Binding<Value>,
        labelKerning: CGFloat? = nil,
        showsDividers: Bool = false,
        extraThumbShadow: Bool = false
    ) {
        segments = options.map { Segment(value: $0.value, label: $0.label) }
        _selection = selection
        self.labelKerning = labelKerning
        self.showsDividers = showsDividers
        self.extraThumbShadow = extraThumbShadow
    }

    var body: some View {
        GeometryReader { proxy in
            let segmentWidth = (proxy.size.width - SegmentedMetrics.innerPadding * 2) / CGFloat(segments.count)
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: Radius.segmentedOuter, style: .continuous)
                    .fill(AppColor.bgTint)

                if showsDividers {
                    dividers(segmentWidth: segmentWidth, trackHeight: proxy.size.height)
                }

                thumb(width: segmentWidth)
                    .offset(x: SegmentedMetrics.innerPadding + segmentWidth * CGFloat(selectedIndex))
                    .animation(
                        AppMotion.ease(duration: AppMotion.Duration.segmentedThumb),
                        value: selection
                    )

                HStack(spacing: 0) {
                    ForEach(segments) { segment in
                        Button {
                            handleTap(segment.value)
                        } label: {
                            label(for: segment)
                        }
                        .buttonStyle(.plain)
                        .frame(width: segmentWidth)
                    }
                }
                .padding(.horizontal, SegmentedMetrics.innerPadding)
            }
            .clipShape(
                RoundedRectangle(cornerRadius: Radius.segmentedOuter, style: .continuous)
            )
        }
        .frame(height: SegmentedMetrics.height)
    }

    private var selectedIndex: Int {
        segments.firstIndex { $0.value == selection } ?? 0
    }

    @ViewBuilder
    private func label(for segment: Segment) -> some View {
        let base = Text(segment.label)
            .font(.system(size: 13, weight: segment.value == selection ? .semibold : .medium))
        Group {
            if let labelKerning {
                base.kerning(labelKerning)
            } else {
                base
            }
        }
        .foregroundStyle(AppColor.textPrimary)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
    }

    private func dividers(segmentWidth: CGFloat, trackHeight: CGFloat) -> some View {
        ForEach(0..<(segments.count - 1), id: \.self) { gap in
            divider(gap: gap, segmentWidth: segmentWidth, trackHeight: trackHeight)
        }
    }

    private func divider(gap: Int, segmentWidth: CGFloat, trackHeight: CGFloat) -> some View {
        let boundaryX = SegmentedMetrics.innerPadding + segmentWidth * CGFloat(gap + 1)
        let neighbourSelected = selectedIndex == gap || selectedIndex == gap + 1
        return Capsule(style: .continuous)
            .fill(AppColor.separator)
            .frame(width: SegmentedMetrics.dividerWidth, height: SegmentedMetrics.dividerHeight)
            .opacity(neighbourSelected ? 0 : 0.9)
            .position(x: boundaryX, y: trackHeight / 2)
            .animation(
                AppMotion.ease(duration: AppMotion.Duration.segmentedThumb),
                value: selection
            )
            .allowsHitTesting(false)
    }

    @ViewBuilder
    private func thumb(width: CGFloat) -> some View {
        let base = RoundedRectangle(cornerRadius: Radius.segmentedThumb, style: .continuous)
            .fill(AppColor.segmentThumb)
            .frame(width: width, height: SegmentedMetrics.height - SegmentedMetrics.innerPadding * 2)
            .padding(.vertical, SegmentedMetrics.innerPadding)
            .directionalBevel(
                cornerRadius: Radius.segmentedThumb,
                highlight: AppColor.borderGlass,
                shadow: AppColor.borderGlassDark
            )
            .shadow(color: Color.black.opacity(0.12), radius: 4, x: 0, y: 3)
        if extraThumbShadow {
            base.shadow(color: Color.black.opacity(0.04), radius: 0.5, x: 0, y: 0)
        } else {
            base
        }
    }

    private func handleTap(_ value: Value) {
        guard value != selection else { return }
        selection = value
    }
}
