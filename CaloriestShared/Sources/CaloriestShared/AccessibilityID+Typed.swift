import Foundation

extension AccessibilityID.Calories {

    public static func mealSectionID(for meal: Meal) -> String {
        switch meal {
        case .breakfast: mealBreakfast
        case .lunch: mealLunch
        case .dinner: mealDinner
        case .other: mealOther
        }
    }

    public static func mealRowID(in meal: Meal, at index: Int) -> String {
        "\(AccessibilityID.MealSection.rowPrefix).\(meal.rawValue).\(index)"
    }
}

extension AccessibilityID.TabBar {

    public static func tabID(for tab: MainTab) -> String {
        switch tab {
        case .calories: tabCalories
        case .profile: tabProfile
        }
    }
}

extension AccessibilityID.Onboarding.Username {

    public static func pillID(for state: UsernamePillState) -> String? {
        switch state {
        case .empty: nil
        case .available: pillAvailable
        case .taken: pillTaken
        case .short: pillShort
        case .invalid: pillInvalid
        }
    }
}

extension AccessibilityID.Onboarding.About {

    public static func sexButtonID(for sex: Sex) -> String {
        switch sex {
        case .male: sexMale
        case .female: sexFemale
        case .preferNotToSay: sexPreferNotToSay
        }
    }
}

extension AccessibilityID.Onboarding.Activity {

    public static func rowID(for level: ActivityLevel) -> String {
        switch level {
        case .sedentary: rowSedentary
        case .light: rowLight
        case .moderate: rowModerate
        case .active: rowActive
        case .veryActive: rowVeryActive
        }
    }
}

extension AccessibilityID.Onboarding.Goal {

    public static func cardID(for goal: Goal) -> String {
        switch goal {
        case .lose: cardLose
        case .maintain: cardMaintain
        case .gain: cardGain
        }
    }
}

extension AccessibilityID.AddFoodSheet.Search {

    public static func tabID(for tab: SearchTab) -> String {
        switch tab {
        case .library: tabLibrary
        case .recent: tabRecent
        case .favorites: tabFavorites
        }
    }
}

extension AccessibilityID.Profile {

    public static func appearanceButtonID(for value: String) -> String {
        switch value {
        case "light": appearanceLight
        case "dark": appearanceDark
        case "system": appearanceSystem
        default: preconditionFailure("Unknown appearance value: \(value)")
        }
    }
}
