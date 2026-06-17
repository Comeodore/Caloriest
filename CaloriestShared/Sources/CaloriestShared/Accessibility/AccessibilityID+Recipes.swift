import Foundation

extension AccessibilityID {

    public enum Recipes {
        public static let view = "recipes.view"
        public static let newRecipeCTA = "recipes.newRecipe"
        public static let emptyState = "recipes.empty"
        public static let emptyNewRecipeButton = "recipes.empty.newRecipe"
        public static let listCard = "recipes.list"
        public static let rowPrefix = "recipes.row"
        public static let undoToast = "recipes.undoToast"
        public static let undoButton = "recipes.undoToast.undo"

        public static func rowID(at index: Int) -> String {
            "\(rowPrefix).\(index)"
        }

        public enum Builder {
            public static let nameStep = "recipes.builder.name"
            public static let nameField = "recipes.builder.name.field"
            public static let nameCounter = "recipes.builder.name.counter"
            public static let liquidToggle = "recipes.builder.name.liquidToggle"
            public static let cancelButton = "recipes.builder.cancel"
            public static let backButton = "recipes.builder.back"
            public static let nameNextButton = "recipes.builder.name.next"
            public static let ingredientsStep = "recipes.builder.ingredients"
            public static let ingredientsNextButton = "recipes.builder.ingredients.next"
            public static let addIngredientRow = "recipes.builder.ingredients.add"
            public static let ingredientRowPrefix = "recipes.builder.ingredients.row"
            public static let gramsFieldPrefix = "recipes.builder.ingredients.grams"
            public static let runningTotal = "recipes.builder.ingredients.total"
            public static let rowUndoToast = "recipes.builder.ingredients.undoToast"
            public static let rowUndoButton = "recipes.builder.ingredients.undoToast.undo"
            public static let reviewStep = "recipes.builder.review"
            public static let cookedWeightField = "recipes.builder.review.cookedWeight"
            public static let cookedWeightCaption = "recipes.builder.review.cookedCaption"
            public static let previewCard = "recipes.builder.review.preview"
            public static let saveButton = "recipes.builder.save"
            public static let saveError = "recipes.builder.review.saveError"

            public static func ingredientRowID(at index: Int) -> String {
                "\(ingredientRowPrefix).\(index)"
            }

            public static func gramsFieldID(rowId: UUID) -> String {
                "\(gramsFieldPrefix).\(rowId.uuidString)"
            }
        }

        public enum Selection {
            public static let view = "recipes.selection.view"
            public static let findNewRow = "recipes.selection.findNew"
            public static let filterField = "recipes.selection.filter"
            public static let filterClearButton = "recipes.selection.filter.clear"
            public static let addButton = "recipes.selection.add"
            public static let emptyState = "recipes.selection.empty"
            public static let rowPrefix = "recipes.selection.row"

            public static func rowID(at index: Int) -> String {
                "\(rowPrefix).\(index)"
            }
        }

        public enum Search {
            public static let view = "recipes.search.view"
            public static let scanChip = "recipes.search.scanChip"
            public static let field = "recipes.search.field"
            public static let clearButton = "recipes.search.clear"
            public static let idleState = "recipes.search.idle"
            public static let missState = "recipes.search.miss"
            public static let resolveError = "recipes.search.resolveError"
            public static let dbSection = "recipes.search.db"
            public static let dbRowPrefix = "recipes.search.db.row"
            public static let dbEmptyCaption = "recipes.search.db.empty"
            public static let geminiSection = "recipes.search.gemini"
            public static let geminiRow = "recipes.search.gemini.row"
            public static let geminiMessage = "recipes.search.gemini.message"

            public static func dbRowID(at index: Int) -> String {
                "\(dbRowPrefix).\(index)"
            }
        }

        public enum Scan {
            public static let view = "recipes.scan.view"
            public static let viewfinder = "recipes.scan.viewfinder"
            public static let foundChip = "recipes.scan.found"
            public static let detectedCard = "recipes.scan.detected"
            public static let addToRecipeButton = "recipes.scan.addToRecipe"
            public static let deniedState = "recipes.scan.denied"
            public static let unsupportedState = "recipes.scan.unsupported"
            public static let notFoundState = "recipes.scan.notFound"
            public static let errorState = "recipes.scan.error"
            public static let openSettingsButton = "recipes.scan.openSettings"
            public static let scanAgainButton = "recipes.scan.scanAgain"
            public static let searchInsteadButton = "recipes.scan.searchInstead"
        }
    }
}
