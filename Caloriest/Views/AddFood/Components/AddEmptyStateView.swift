import SwiftUI

struct AddEmptyStateView<Actions: View>: View {

    let title: String
    let message: String?
    @ViewBuilder let actions: () -> Actions

    init(
        title: String,
        message: String? = nil,
        @ViewBuilder actions: @escaping () -> Actions
    ) {
        self.title = title
        self.message = message
        self.actions = actions
    }

    var body: some View {
        VStack(spacing: 0) {
            stackedGroup
                .padding(.top, 24)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var stackedGroup: some View {
        VStack(spacing: 0) {
            titleText
                .multilineTextAlignment(.center)
            if message != nil {
                messageText
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 270)
                    .padding(.top, 7)
            }
            actionRow
                .padding(.top, 18)
        }
    }

    private var titleText: some View {
        Text(title)
            .font(.system(size: 19, weight: .semibold))
            .kerning(-0.4)
            .foregroundStyle(AppColor.textPrimary)
    }

    private var messageText: some View {
        Text(message ?? "")
            .font(AppFont.footnote)
            .foregroundStyle(AppColor.textSecondary)
            .lineSpacing(2)
    }

    private var actionRow: some View {
        HStack(spacing: 9) {
            actions()
        }
        .frame(maxWidth: .infinity)
    }
}
