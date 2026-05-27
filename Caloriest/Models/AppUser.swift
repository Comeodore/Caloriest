@preconcurrency import FirebaseFirestore
import Foundation

struct AppUser: Codable, Identifiable, Equatable {

    enum CodingKeys: String, CodingKey {
        case id
        case username
        case displayName
        case shareLibrary
        case profileComplete
        case createdAt
        case updatedAt
    }

    @DocumentID var id: String?
    var username: String
    var displayName: String?
    var shareLibrary: Bool = false
    var profileComplete: Bool = false
    @ServerTimestamp var createdAt: Timestamp?
    @ServerTimestamp var updatedAt: Timestamp?

    init(
        id: String? = nil,
        username: String = "",
        displayName: String? = nil,
        shareLibrary: Bool = false,
        profileComplete: Bool = false,
        createdAt: Timestamp? = nil,
        updatedAt: Timestamp? = nil
    ) {
        self._id = DocumentID(wrappedValue: id)
        self.username = username
        self.displayName = displayName
        self.shareLibrary = shareLibrary
        self.profileComplete = profileComplete
        self._createdAt = ServerTimestamp(wrappedValue: createdAt)
        self._updatedAt = ServerTimestamp(wrappedValue: updatedAt)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self._id = try container.decode(DocumentID<String>.self, forKey: .id)
        self.username = try container.decodeIfPresent(String.self, forKey: .username) ?? ""
        self.displayName = try container.decodeIfPresent(String.self, forKey: .displayName)
        self.shareLibrary = try container.decodeIfPresent(Bool.self, forKey: .shareLibrary) ?? false
        self.profileComplete = try container.decodeIfPresent(Bool.self, forKey: .profileComplete) ?? false
        self._createdAt = try container.decodeIfPresent(ServerTimestamp<Timestamp>.self, forKey: .createdAt)
            ?? ServerTimestamp(wrappedValue: nil)
        self._updatedAt = try container.decodeIfPresent(ServerTimestamp<Timestamp>.self, forKey: .updatedAt)
            ?? ServerTimestamp(wrappedValue: nil)
    }
}
