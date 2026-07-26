import SwiftUI

struct AddEmptyStateView<Actions: View>: View {

    private static var crossMark: String {
        "\u{274C}"
    }

    let title: String
    let message: String?
    let topAnchored: Bool
    @ViewBuilder let actions: () -> Actions

    init(
        title: String,
        message: String? = nil,
        topAnchored: Bool = false,
        @ViewBuilder actions: @escaping () -> Actions
    ) {
        self.title = title
        self.message = message
        self.topAnchored = topAnchored
        self.actions = actions
    }

    var body: some View {
        VStack(spacing: 0) {
            if topAnchored {
                stackedGroup
                    .padding(.top, 40)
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
            medallion
            titleText
                .multilineTextAlignment(.center)
                .padding(.top, 18)
            if message != nil {
                messageText
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 270)
                    .padding(.top, 7)
            }
            if hasActions {
                actionRow
                    .padding(.top, 26)
            }
        }
        .padding(.horizontal, 4)
    }

    private var hasActions: Bool {
        Actions.self != EmptyView.self
    }

    private var titleText: some View {
        Text(title)
            .font(.system(size: 19, weight: .semibold, design: .default))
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

    private var medallion: some View {
        Text(Self.crossMark)
            .font(.system(size: 52))
            .frame(height: 64)
    }
}

extension AddEmptyStateView where Actions == EmptyView {

    init(title: String, message: String? = nil, topAnchored: Bool = false) {
        self.init(title: title, message: message, topAnchored: topAnchored) { EmptyView() }
    }
}
