import SwiftUI

struct OnbCta: View {

    let title: LocalizedStringKey
    let missing: String?
    let isBusy: Bool
    let onMissing: () -> Void
    let onTap: () -> Void

    @Environment(\.formHint) private var hint

    init(
        _ title: LocalizedStringKey,
        missing: String? = nil,
        isBusy: Bool = false,
        onMissing: @escaping () -> Void = {},
        onTap: @escaping () -> Void
    ) {
        self.title = title
        self.missing = missing
        self.isBusy = isBusy
        self.onMissing = onMissing
        self.onTap = onTap
    }

    private var looksDisabled: Bool {
        isBusy || missing != nil
    }

    var body: some View {
        Button {
            hint.act(unless: missing, onProblem: onMissing, action: onTap)
        } label: {
            Text(title)
        }
        .buttonStyle(.main(isReady: !looksDisabled, fill: AppColor.Onb.cta))
        .shadow(color: looksDisabled ? .clear : AppColor.Onb.ctaShadow, radius: 20, x: 0, y: 10)
        .disabled(isBusy)
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .padding(.bottom, 18)
    }
}
