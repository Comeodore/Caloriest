import SwiftUI

struct NewProductChips: View {

    let onScan: () -> Void
    var onSearchOnline: (() -> Void)?
    let onCreate: () -> Void

    var body: some View {
        HStack(spacing: 9) {
            ActionChip(
                label: String(localized: "Scan"),
                systemImage: "barcode.viewfinder",
                tint: AppColor.accentSystem,
                onTap: onScan
            )
            if let onSearchOnline {
                ActionChip(
                    label: String(localized: "Search online"),
                    systemImage: "magnifyingglass",
                    tint: AppColor.accentCarbs,
                    onTap: onSearchOnline
                )
            }
            ActionChip(
                label: String(localized: "Create"),
                systemImage: "pencil",
                tint: AppColor.accentCarbs,
                onTap: onCreate
            )
        }
    }
}
