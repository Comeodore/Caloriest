import Foundation

extension AccessibilityID.Recipes {

    public enum Sharing {
        public static let button = "recipes.share.button"
        public static let doneButton = "recipes.share.doneButton"
        public static let sendBar = "recipes.share.sendBar"
        public static let capToast = "recipes.share.capToast"

        public enum Options {
            public static let container = "recipes.share.options"
            public static let qr = "recipes.share.options.qr"
            public static let file = "recipes.share.options.file"
        }

        public enum QR {
            public static let view = "recipes.share.qr"
            public static let code = "recipes.share.qr.code"
            public static let error = "recipes.share.qr.error"
        }
    }
}
