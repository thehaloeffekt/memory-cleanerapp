import Foundation

nonisolated struct ContactCleanupGroup: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let subtitle: String
    let contacts: [ContactCleanupItem]
    let recommendedKeeperID: String?
    let suggestedAction: String
    let confidence: Double
    let matchReason: String

    init(
        id: String,
        title: String,
        subtitle: String,
        contacts: [ContactCleanupItem],
        recommendedKeeperID: String?,
        suggestedAction: String,
        confidence: Double,
        matchReason: String = "Same contact details"
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.contacts = contacts
        self.recommendedKeeperID = recommendedKeeperID
        self.suggestedAction = suggestedAction
        self.confidence = confidence
        self.matchReason = matchReason
    }

    var selectedCleanupCount: Int {
        contacts.filter { !$0.isKeeper && !$0.isProtected }.count
    }

    var recommendedKeepCount: Int {
        contacts.filter(\.isKeeper).count
    }
}
