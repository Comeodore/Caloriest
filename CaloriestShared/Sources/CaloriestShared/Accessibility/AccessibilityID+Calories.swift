extension AccessibilityID {

    public enum Calories {
        public static let view = "calories.view"
        public static let titleRow = "calories.title"
        public static let heroCard = "calories.hero"
        public static let weekNav = "calories.weekNav"
        public static let mealBreakfast = "calories.meal.breakfast"
        public static let mealLunch = "calories.meal.lunch"
        public static let mealDinner = "calories.meal.dinner"
        public static let mealOther = "calories.meal.other"
        public static let undoToast = "calories.undoToast"
        public static let undoButton = "calories.undoToast.undo"

        public enum WeekNav {
            public static let currentDayCell = "calories.weekNav.currentDay"
        }

        public enum EditEntry {
            public static let sheet = "calories.editEntry.sheet"
            public static let nameField = "calories.editEntry.name"
            public static let gramsField = "calories.editEntry.grams"
            public static let unitLabel = "calories.editEntry.unit"
            public static let stepperMinus = "calories.editEntry.minus"
            public static let stepperPlus = "calories.editEntry.plus"
            public static let livePreview = "calories.editEntry.preview"
            public static let saveButton = "calories.editEntry.save"
        }
    }

    public enum MealSection {
        public static let header = "mealSection.header"
        public static let addButton = "mealSection.add"
        public static let rowPrefix = "mealSection.row"
        public static let rowSubtitlePrefix = "mealSection.rowSubtitle"
    }
}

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

extension AccessibilityID.Calories.WeekNav {

    public static func dayCell(column: Int) -> String {
        "calories.weekNav.day.\(column)"
    }
}
