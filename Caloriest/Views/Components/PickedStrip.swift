import SwiftUI

struct PickedStrip<Item: Identifiable, Token: View>: View {

    private static var margin: CGFloat { 16 }
    private static var line: String { "line" }

    let items: [Item]
    @ViewBuilder let token: (Item) -> Token

    @State private var lineWidth: CGFloat = 0
    @State private var visibleWidth: CGFloat = 0

    var body: some View {
        ZStack {
            if !items.isEmpty {
                line
                    .transition(.opacity)
            }
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: items.map(\.id))
    }

    private var line: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(items) { item in
                        token(item)
                            .transition(.scale(scale: 0.8).combined(with: .opacity))
                    }
                }
                .padding(.horizontal, Self.margin)
                .frame(minWidth: visibleWidth, minHeight: PickedStripMetrics.height, alignment: .leading)
                .id(Self.line)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
                    defer { lineWidth = width }
                    guard width > lineWidth else { return }
                    Task {
                        withAnimation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb)) {
                            proxy.scrollTo(Self.line, anchor: .trailing)
                        }
                    }
                }
            }
            .defaultScrollAnchor(.trailing)
            .scrollIndicators(.hidden)
            .frame(height: PickedStripMetrics.height)
            .sideFade(within: Self.margin)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { visibleWidth = $0 }
        }
    }
}

enum PickedStripMetrics {

    static let height: CGFloat = 44
}

struct PickedToken: View {

    private static let height: CGFloat = 34
    private static let photoSize: CGFloat = 24
    private static let nameWidth: CGFloat = 76

    let imageURL: String?
    let name: String
    let onRemove: () -> Void

    var body: some View {
        Button(action: onRemove) {
            HStack(spacing: 6) {
                photo
                NaturalWidth(limit: Self.nameWidth) {
                    Text(name)
                        .font(AppFont.chipLabel)
                        .foregroundStyle(AppColor.textPrimary)
                        .lineLimit(1)
                }
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(AppColor.textTertiary)
            }
            .padding(.leading, photo.url == nil ? 11 : 5)
            .padding(.trailing, 11)
            .frame(height: Self.height)
            .background(Capsule(style: .continuous).fill(AppColor.bgTint))
            .contentShape(.interaction, Rectangle().inset(by: (Self.height - PickedStripMetrics.height) / 2))
            .contextMenuLiftShape(Self.height / 2)
        }
        .buttonStyle(.scalePress)
    }

    private var photo: PhotoChip {
        PhotoChip(imageURL: imageURL, size: Self.photoSize, radius: Self.photoSize / 2)
    }
}

private struct NaturalWidth: Layout {

    let limit: CGFloat

    func sizeThatFits(proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        subviews.first?.sizeThatFits(ProposedViewSize(width: limit, height: nil)) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
