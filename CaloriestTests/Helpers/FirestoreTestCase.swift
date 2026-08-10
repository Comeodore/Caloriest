import FirebaseCore
@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
class FirestoreTestCase: BaseTestCase {

    private static var _testApp: FirebaseApp?
    private static var _testFirestore: Firestore?

    static let testAppName = "CaloriestTestsApp"

    override class func setUp() {
        super.setUp()
        guard FirebaseApp.app(name: testAppName) == nil else { return }
        guard let path = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist"),
              let opts = FirebaseOptions(contentsOfFile: path) else {
            fatalError("GoogleService-Info.plist not found in test host bundle")
        }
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
        guard let db = FirestoreTestCase._testFirestore else {
            fatalError("testFirestore accessed before FirestoreTestCase.setUp() ran")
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

    func firestoreDecodeDict<T: Codable>(
        _ dict: [String: Any],
        as type: T.Type,
        documentPath: String = "test/doc"
    ) throws -> T {
        let ref = testFirestore.document(documentPath)
        return try Firestore.Decoder().decode(T.self, from: dict, in: ref)
    }
}
