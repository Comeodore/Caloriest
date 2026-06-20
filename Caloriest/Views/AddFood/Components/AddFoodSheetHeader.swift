import CaloriestShared
import SwiftUI

struct AddFoodSheetHeader: View {

    enum LeadingControl {
        case cancel(onTap: () -> Void)
        case back(onTap: () -> Void)
    }

    let title: String
    let leading: LeadingControl
    let doneTitle: String
    let doneIdentifier: String?
    let doneEnabled: Bool
    let onDone: () -> Void

    init(
        title: String,
        leading: LeadingControl,
        doneTitle: String = "Done",
        doneIdentifier: String? = nil,
        doneEnabled: Bool,
        onDone: @escaping () -> Void
    ) {
        self.title = title
        self.leading = leading
        self.doneTitle = doneTitle
        self.doneIdentifier = doneIdentifier
        self.doneEnabled = doneEnabled
        self.onDone = onDone
    }

    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                leadingButton
                Spacer()
                doneButton
            }
            Text(title)
                .font(AppFont.headline)
                .kerning(-0.43)
                .foregroundStyle(AppColor.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
                .padding(.horizontal, 80)
        }
        .frame(height: 44)
        .padding(.horizontal, 8)
        .padding(.top, 14)
    }

    @ViewBuilder
    private var leadingButton: some View {
        switch leading {
        case let .cancel(onTap):
            Button(action: onTap) {
                Text("Cancel")
                    .font(AppFont.body)
                    .foregroundStyle(AppColor.textLink)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancel")
            .accessibilityIdentifier(AccessibilityID.AddFoodSheet.dismissButton)
        case let .back(onTap):
            Button(action: onTap) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(AppColor.textLink)
                    Text("Back")
                        .font(AppFont.body)
                        .foregroundStyle(AppColor.textLink)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back")
        }
    }

    private var doneButton: some View {
        Button {
            guard doneEnabled else { return }
            onDone()
        } label: {
            Text(doneTitle)
                .font(AppFont.headline)
                .foregroundStyle(doneEnabled ? AppColor.textLink : AppColor.textTertiary)
                .padding(.horizontal, 8)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!doneEnabled)
        .accessibilityLabel(doneTitle)
        .accessibilityIdentifier(doneIdentifier ?? "")
    }
}
