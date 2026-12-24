import SwiftUI

struct SearchField: View {

    let placeholder: LocalizedStringKey
    @Binding var text: String
    let isFocused: FocusState<Bool>.Binding
    var submitLabel: SubmitLabel = .search
    let onSubmit: () -> Void
    let onClear: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(AppColor.textSecondary)
            TextField(placeholder, text: $text)
                .font(AppFont.body)
                .kerning(-0.43)
                .foregroundStyle(AppColor.textPrimary)
                .focused(isFocused)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(submitLabel)
                .onSubmit(onSubmit)
            if !text.isEmpty {
                Button(action: onClear) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(AppColor.textTertiary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, -11)
            }
        }
        .padding(.horizontal, 11)
        .frame(height: 44)
        .background(
            RoundedRectangle(cornerRadius: Radius.searchRow, style: .continuous)
                .fill(AppColor.bgTint)
        )
    }
}
