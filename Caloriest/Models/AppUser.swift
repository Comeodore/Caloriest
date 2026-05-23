@preconcurrency import FirebaseFirestore
import Foundation

struct AppUser: Codable, Identifiable, Equatable {

    @DocumentID var id: String?
    var username: String?
    var displayName: String?
    var shareLibrary: Bool = false
    var profileComplete: Bool = false
    @ServerTimestamp var createdAt: Timestamp?
    @ServerTimestamp var updatedAt: Timestamp?
}
