import SwiftUI

struct FirstMealCard: View {

    let onAdd: () -> Void

    var body: some View {
        CaloriesCardSurface(padding: 20) {
            VStack(spacing: 6) {
                Image(systemName: "fork.knife")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(AppColor.textSecondary)
                    .padding(.bottom, 4)
                Text("Your diary is empty")
                    .font(AppFont.headline)
                    .kerning(-0.43)
                    .foregroundStyle(AppColor.textPrimary)
                Text("Scan a barcode, search the shops or type a product in yourself.")
                    .font(AppFont.subhead)
                    .foregroundStyle(AppColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button(action: onAdd) {
                    Text("Add your first meal")
                        .font(AppFont.headline)
                        .kerning(-0.43)
                        .foregroundStyle(AppColor.textOnAccent)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(Capsule(style: .continuous).fill(AppColor.accentCta))
                        .contentShape(Capsule(style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(.top, 14)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
        }
    }
}
