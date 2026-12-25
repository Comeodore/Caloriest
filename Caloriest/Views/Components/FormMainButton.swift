import SwiftUI

struct FormMainButton: View {

    private static let halfSwap = AppMotion.ease(duration: AppMotion.Duration.countLabelSlide / 2)
    private static let titleSwap = AnyTransition.asymmetric(
        insertion: .opacity.animation(halfSwap.delay(AppMotion.Duration.countLabelSlide / 2)),
        removal: .opacity.animation(halfSwap)
    )

    let title: String
    var systemImage: String?
    var problem: String?
    var isBusy: Bool = false
    var onBlocked: () -> Void = {}
    let onTap: () -> Void

    @Environment(\.formHint) private var hint

    var body: some View {
        Button {
            hint.act(unless: problem, onProblem: onBlocked, action: onTap)
        } label: {
            ZStack {
                MainButtonLabel(title: title, systemImage: systemImage, isBusy: isBusy)
                    .id(title)
                    .transition(Self.titleSwap)
            }
        }
        .buttonStyle(.main(isReady: problem == nil))
        .allowsHitTesting(!isBusy)
        .withdrawsHint(of: problem)
    }
}
