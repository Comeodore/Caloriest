import SwiftUI

struct SearchingPlaceholder: View {

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<3, id: \.self) { index in
                placeholderRow
                    .overlay(alignment: .bottom) {
                        if index < 2 {
                            Rectangle()
                                .fill(AppColor.separator)
                                .frame(height: 0.5)
                        }
                    }
            }
        }
        .opacity(0.5)
    }

    private var placeholderRow: some View {
        HStack(alignment: .center, spacing: 12) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(AppColor.bgTint)
                .frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 6) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(AppColor.bgTint)
                    .frame(height: 14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.trailing, 80)
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(AppColor.bgTint)
                    .frame(height: 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.trailing, 160)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}
