import SwiftUI

struct OnbCta: View {

    let title: LocalizedStringResource
    let missing: String?
    let isBusy: Bool
    let onTap: () -> Void

    init(
        _ title: LocalizedStringResource,
        missing: String? = nil,
        isBusy: Bool = false,
        onTap: @escaping () -> Void
    ) {
        self.title = title
        self.missing = missing
        self.isBusy = isBusy
        self.onTap = onTap
    }

    var body: some View {
        FormMainButton(title: String(localized: title), problem: missing, isBusy: isBusy, onTap: onTap)
            .padding(.horizontal, 20)
            .padding(.top, 6)
            .padding(.bottom, 18)
    }
}
