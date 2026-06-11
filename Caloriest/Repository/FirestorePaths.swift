@preconcurrency import FirebaseFirestore
import Foundation

nonisolated enum FirestorePaths {

    static let usersCollection = "users"
    static let diaryCollection = "diary"
    static let foodsCollection = "foods"
    static let dishesCollection = "dishes"
    static let ingredientsCollection = "ingredients"
    static let weightsCollection = "weights"
    static let privateCollection = "private"
    static let privateProfileDoc = "profile"
    static let usernamesCollection = "usernames"

    static func users(_ db: Firestore) -> CollectionReference {
        db.collection(usersCollection)
    }

    static func userDoc(_ db: Firestore, _ uid: String) -> DocumentReference {
        users(db).document(uid)
    }

    static func diary(_ db: Firestore, _ uid: String) -> CollectionReference {
        userDoc(db, uid).collection(diaryCollection)
    }

    static func foods(_ db: Firestore, _ uid: String) -> CollectionReference {
        userDoc(db, uid).collection(foodsCollection)
    }

    static func dishes(_ db: Firestore, _ uid: String) -> CollectionReference {
        userDoc(db, uid).collection(dishesCollection)
    }

    static func ingredients(_ db: Firestore, _ uid: String) -> CollectionReference {
        userDoc(db, uid).collection(ingredientsCollection)
    }

    static func weights(_ db: Firestore, _ uid: String) -> CollectionReference {
        userDoc(db, uid).collection(weightsCollection)
    }

    static func privateProfile(_ db: Firestore, _ uid: String) -> DocumentReference {
        userDoc(db, uid).collection(privateCollection).document(privateProfileDoc)
    }

    static func usernames(_ db: Firestore) -> CollectionReference {
        db.collection(usernamesCollection)
    }

    static func usernameDoc(_ db: Firestore, _ name: String) -> DocumentReference {
        usernames(db).document(name)
    }
}
