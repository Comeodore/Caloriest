extension AccessibilityID {

    public enum AddFoodSheet {
        public static let sheet = "addFoodSheet.sheet"
        public static let dismissButton = "addFoodSheet.dismiss"

        public enum Search {
            public static let field = "addFoodSheet.search.field"
            public static let submitButton = "addFoodSheet.search.submit"
            public static let clearButton = "addFoodSheet.search.clear"
            public static let tabLibrary = "addFoodSheet.search.tab.library"
            public static let tabRecent = "addFoodSheet.search.tab.recent"
            public static let tabFavorites = "addFoodSheet.search.tab.favorites"
            public static let resultsList = "addFoodSheet.search.results"
            public static let emptyState = "addFoodSheet.search.empty"
            public static let chipScan = "addFoodSheet.search.chip.scan"
            public static let chipQuick = "addFoodSheet.search.chip.quick"
        }

        public enum Scan {
            public static let viewfinder = "addFoodSheet.scan.viewfinder"
            public static let permissionDeniedState = "addFoodSheet.scan.permissionDenied"
            public static let unsupportedState = "addFoodSheet.scan.unsupported"
            public static let notFoundState = "addFoodSheet.scan.notFound"
            public static let notFoundAddManuallyButton = "addFoodSheet.scan.notFound.addManually"
            public static let errorState = "addFoodSheet.scan.error"
            public static let errorAddManuallyButton = "addFoodSheet.scan.error.addManually"
        }

        public enum QuickAdd {
            public static let nameField = "addFoodSheet.quickAdd.name"
            public static let kcalField = "addFoodSheet.quickAdd.kcal"
            public static let kcalDecrement = "addFoodSheet.quickAdd.kcal.minus"
            public static let kcalIncrement = "addFoodSheet.quickAdd.kcal.plus"
            public static let proteinField = "addFoodSheet.quickAdd.protein"
            public static let fatField = "addFoodSheet.quickAdd.fat"
            public static let carbsField = "addFoodSheet.quickAdd.carbs"
            public static let saveButton = "addFoodSheet.quickAdd.save"
            public static let keyboardDoneButton = "addFoodSheet.quickAdd.keyboardDone"
            public static let keyboardPreviousButton = "addFoodSheet.quickAdd.keyboardPrevious"
            public static let keyboardNextButton = "addFoodSheet.quickAdd.keyboardNext"
        }

        public enum Portion {
            public static let gramsField = "addFoodSheet.portion.grams"
            public static let stepperMinus = "addFoodSheet.portion.minus"
            public static let stepperPlus = "addFoodSheet.portion.plus"
            public static let livePreview = "addFoodSheet.portion.preview"
            public static let addButton = "addFoodSheet.portion.add"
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
