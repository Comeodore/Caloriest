import SwiftUI

struct AddEmptyStateView<Actions: View>: View {

    let title: String
    let message: String?
    let topAnchored: Bool
    let systemImage: String?
    @ViewBuilder let actions: () -> Actions

    init(
        title: String,
        message: String? = nil,
        topAnchored: Bool = false,
        systemImage: String? = "magnifyingglass",
        @ViewBuilder actions: @escaping () -> Actions
    ) {
        self.title = title
        self.message = message
        self.topAnchored = topAnchored
        self.systemImage = systemImage
        self.actions = actions
    }

    var body: some View {
        VStack(spacing: 0) {
            if topAnchored {
                stackedGroup
                    .padding(.top, systemImage == nil ? 24 : 40)
                Spacer(minLength: 0)
            } else {
                Spacer(minLength: 0)
                stackedGroup
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var stackedGroup: some View {
        VStack(spacing: 0) {
            if let systemImage {
                medallion(systemImage)
                    .padding(.bottom, 18)
            }
            titleText
                .multilineTextAlignment(.center)
            if message != nil {
                messageText
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 270)
                    .padding(.top, 7)
            }
            if hasActions {
                actionRow
                    .padding(.top, systemImage == nil ? 18 : 26)
            }
        }
    }

    private var hasActions: Bool {
        Actions.self != EmptyView.self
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

    private func medallion(_ systemImage: String) -> some View {
        Image(systemName: systemImage)
            .font(.system(size: 26, weight: .medium))
            .foregroundStyle(AppColor.textSecondary)
            .frame(width: 60, height: 60)
            .background(AppColor.bgTint, in: Circle())
    }
}

extension AddEmptyStateView where Actions == EmptyView {

    init(title: String, message: String? = nil, topAnchored: Bool = false) {
        self.init(title: title, message: message, topAnchored: topAnchored) { EmptyView() }
    }
}
