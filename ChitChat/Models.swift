import Foundation
import SwiftData

@Model
final class UserAccount {
    @Attribute(.unique) var id: String // stable auth id (Apple user id, local_..., google_...)
    var displayName: String
    @Relationship(deleteRule: .cascade) var profiles: [ChildProfile] = []

    init(id: String, displayName: String) {
        self.id = id
        self.displayName = displayName
    }
}

@Model
final class ChildProfile {
    @Attribute(.unique) var id: UUID
    var name: String
    var avatarSymbol: String

    // Backlink to account
    var account: UserAccount?

    // Progress summary
    var lastStageRaw: Int
    var score: Int

    init(id: UUID = UUID(), name: String, avatarSymbol: String = "person.circle", account: UserAccount? = nil, lastStageRaw: Int = 0, score: Int = 0) {
        self.id = id
        self.name = name
        self.avatarSymbol = avatarSymbol
        self.account = account
        self.lastStageRaw = lastStageRaw
        self.score = score
    }
}

@Model
final class WritingProgress {
    @Attribute(.unique) var id: UUID
    var profile: ChildProfile?
    var stageRaw: Int
    var score: Int
    var updatedAt: Date

    init(id: UUID = UUID(), profile: ChildProfile? = nil, stageRaw: Int, score: Int, updatedAt: Date = .now) {
        self.id = id
        self.profile = profile
        self.stageRaw = stageRaw
        self.score = score
        self.updatedAt = updatedAt
    }
}
