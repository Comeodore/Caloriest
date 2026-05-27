import Foundation

public extension AccessibilityID.Calories {

    static func mealSectionID(for meal: Meal) -> String {
        switch meal {
        case .breakfast: mealBreakfast
        case .lunch: mealLunch
        case .dinner: mealDinner
        case .other: mealOther
        }
    }
}

public extension AccessibilityID.TabBar {

    static func tabID(for tab: MainTab) -> String {
        switch tab {
        case .calories: tabCalories
        case .profile: tabProfile
        }
    }
}

public extension AccessibilityID.Onboarding.Username {

    static func pillID(for state: UsernamePillState) -> String? {
        switch state {
        case .empty: nil
        case .available: pillAvailable
        case .taken: pillTaken
        case .short: pillShort
        case .invalid: pillInvalid
        }
    }
}

public extension AccessibilityID.Onboarding.About {

    static func sexButtonID(for sex: Sex) -> String {
        switch sex {
        case .male: sexMale
        case .female: sexFemale
        case .preferNotToSay: sexPreferNotToSay
        }
    }
}

public extension AccessibilityID.Onboarding.Activity {

    static func rowID(for level: ActivityLevel) -> String {
        switch level {
        case .sedentary: rowSedentary
        case .light: rowLight
        case .moderate: rowModerate
        case .active: rowActive
        case .veryActive: rowVeryActive
        }
    }
}

public extension AccessibilityID.Onboarding.Goal {

    static func cardID(for goal: Goal) -> String {
        switch goal {
        case .lose: cardLose
        case .maintain: cardMaintain
        case .gain: cardGain
        }
    }
}
