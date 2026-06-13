import CaloriestShared
import OSLog
import SwiftUI

enum AddSheetRoute: Hashable {
    case scan
    case quickAdd
    case portion(SelectedFood)
}

struct AddFoodSheet: View {

    private static let logger: Logger = .caloriest(.addFood)

    let meal: Meal
    let uid: String
    let day: CalendarDay
    let libraryFoods: [Food]
    let favoriteFoods: [Food]
    let recentDiary: [DiaryEntry]

    @Environment(\.dismiss) private var dismiss
    @State private var route: [AddSheetRoute] = []

    var body: some View {
        NavigationStack(path: $route) {
            SearchView(
                meal: meal,
                uid: uid,
                route: $route,
                libraryFoods: libraryFoods,
                favoriteFoods: favoriteFoods,
                recentDiary: recentDiary,
                onCancel: handleCancel
            )
            .navigationDestination(for: AddSheetRoute.self) { destination in
                switch destination {
                case .scan:
                    ScanView(meal: meal, uid: uid, route: $route)
                case .quickAdd:
                    QuickAddView(meal: meal, uid: uid, day: day, route: $route, onClose: handleCancel)
                case let .portion(selected):
                    PortionPickerView(
                        selected: selected,
                        meal: meal,
                        uid: uid,
                        day: day,
                        route: $route,
                        onCommitted: handleCancel
                    )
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
