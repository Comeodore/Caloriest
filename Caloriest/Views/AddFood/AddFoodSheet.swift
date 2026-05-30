import CaloriestShared
import OSLog
import SwiftUI

enum AddSheetRoute: Hashable {
    case scan
    case quickAdd
    case portion(SelectedFood)
}

struct AddFoodSheet: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "AddFood")

    let meal: Meal
    let uid: String

    @Environment(\.dismiss) private var dismiss
    @State private var route: [AddSheetRoute] = []

    var body: some View {
        NavigationStack(path: $route) {
            SearchView(meal: meal, uid: uid, route: $route, onCancel: handleCancel)
                .navigationDestination(for: AddSheetRoute.self) { destination in
                    switch destination {
                    case .scan:
                        ScanView(meal: meal, uid: uid, route: $route)
                    case .quickAdd:
                        QuickAddView(meal: meal, uid: uid, route: $route, onClose: handleCancel)
                    case let .portion(selected):
                        PortionPickerPlaceholderView(selected: selected, meal: meal)
                    }
                }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.AddFoodSheet.sheet)
        .onAppear {
            Self.logger.info("[AddFood] AddFoodSheet.appear meal=\(meal.rawValue, privacy: .public) uid=\(uid, privacy: .private)")
        }
        .onDisappear {
            Self.logger.info("[AddFood] AddFoodSheet.disappear meal=\(meal.rawValue, privacy: .public)")
        }
    }

    private func handleCancel() {
        Self.logger.info("[AddFood] AddFoodSheet.cancel meal=\(meal.rawValue, privacy: .public)")
        dismiss()
    }
}
