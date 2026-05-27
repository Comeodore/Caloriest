@testable import Caloriest
@preconcurrency import FirebaseFirestore
import FirebaseCore
import XCTest

@MainActor
class BaseTestCase: XCTestCase {

    private static var _testApp: FirebaseApp?
    private static var _testFirestore: Firestore?

    static let testAppName = "CaloriestTestsApp"

    override class func setUp() {
        super.setUp()
        guard FirebaseApp.app(name: testAppName) == nil else { return }
        let opts = FirebaseOptions(
            googleAppID: "1:692692254188:ios:499d6bec7a4230fbd714c9",
            gcmSenderID: "692692254188"
        )
        opts.apiKey = "AIzaSyAaecXG6sJbfPvrRnCnwRms2Yz_X7bnMp0"
        opts.projectID = "caloriest-febf1"
        opts.storageBucket = "caloriest-febf1.firebasestorage.app"
        opts.bundleID = "comeodore.Caloriest"
        FirebaseApp.configure(name: testAppName, options: opts)
        guard let app = FirebaseApp.app(name: testAppName) else { return }
        _testApp = app
        let db = Firestore.firestore(app: app)
        let settings = FirestoreSettings()
        settings.cacheSettings = MemoryCacheSettings()
        db.settings = settings
        _testFirestore = db
    }

    var testFirestore: Firestore {
        guard let db = BaseTestCase._testFirestore else {
            fatalError("testFirestore accessed before BaseTestCase.setUp() ran")
        }
        return db
    }

    private func replacingServerTimestampSentinels(_ dict: [String: Any]) -> [String: Any] {
        dict.mapValues { value -> Any in
            let typeName = String(describing: type(of: value))
            if typeName.contains("ServerTimestamp") || typeName.contains("FieldValue") {
                return NSNull()
            }
            if let nested = value as? [String: Any] {
                return replacingServerTimestampSentinels(nested)
            }
            return value
        }
    }

    func firestoreRoundTrip<T: Codable>(_ value: T, documentPath: String = "test/doc") throws -> T {
        let raw = try Firestore.Encoder().encode(value)
        let dict = replacingServerTimestampSentinels(raw)
        let ref = testFirestore.document(documentPath)
        return try Firestore.Decoder().decode(T.self, from: dict, in: ref)
    }

    func firestoreDecodeDict<T: Codable>(_ dict: [String: Any], as type: T.Type,
                                         documentPath: String = "test/doc") throws -> T {
        let ref = testFirestore.document(documentPath)
        return try Firestore.Decoder().decode(T.self, from: dict, in: ref)
    }

    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = false
    }
}
