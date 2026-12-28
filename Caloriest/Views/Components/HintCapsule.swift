import SwiftUI

struct HintSlot: View {

    let leading: CGFloat
    let trailing: CGFloat

    var body: some View {
        CenteredTitleLayout(gap: SheetHeader.titleGap) {
            Color.clear.frame(width: leading, height: SheetHeader.barHeight)
            HintCapsule()
            Color.clear.frame(width: trailing, height: SheetHeader.barHeight)
        }
        .frame(height: SheetHeader.barHeight)
        .allowsHitTesting(false)
    }
}

struct HintCapsule: View {

    private static let radius = SheetHeader.barHeight / 2

    @Environment(\.shownHint) private var hint

    var body: some View {
        ZStack {
            if let hint {
                capsule(hint)
                    .id(hint.id)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .padding(.horizontal, 4)
        .animation(AppMotion.standard(duration: AppMotion.Duration.toastIn), value: hint)
        .allowsHitTesting(false)
    }

    private func capsule(_ hint: FormHint) -> some View {
        HStack(spacing: 8) {
            Image(systemName: hint.isProblem ? "exclamationmark.circle.fill" : "info.circle.fill")
                .font(AppFont.subhead.weight(.medium))
                .foregroundStyle(hint.isProblem ? AppColor.destructive : AppColor.accentSystem)
            SpareWidth {
                ViewThatFits(in: .horizontal) {
                    Text(hint.text)
                        .font(AppFont.subhead.weight(.medium))
                        .lineLimit(1)
                    Text(hint.text)
                        .font(AppFont.footnote.weight(.medium))
                        .lineLimit(2)
                        .minimumScaleFactor(0.6)
                        .multilineTextAlignment(.center)
                }
            }
            .foregroundStyle(AppColor.textPrimary)
        }
        .padding(.leading, 14)
        .padding(.trailing, 18)
        .frame(height: SheetHeader.barHeight)
        .toastSurface(RoundedRectangle(cornerRadius: Self.radius, style: .continuous))
    }
}

private struct SpareWidth: Layout {

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        guard let content = subviews.first else { return .zero }
        let size = content.sizeThatFits(proposal)
        return CGSize(width: min(size.width.rounded(.up) + 1, proposal.width ?? .infinity), height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        subviews.first?.place(
            at: CGPoint(x: bounds.midX, y: bounds.midY),
            anchor: .center,
            proposal: ProposedViewSize(bounds.size)
        )
    }
}

extension View {

    func hiddenUnderHint() -> some View {
        modifier(HiddenUnderHint())
    }
}

private struct HiddenUnderHint: ViewModifier {

    @Environment(\.isHintShown) private var isHintShown

    func body(content: Content) -> some View {
        content
            .opacity(isHintShown ? 0 : 1)
            .animation(AppMotion.standard(duration: AppMotion.Duration.toastIn), value: isHintShown)
    }
}
