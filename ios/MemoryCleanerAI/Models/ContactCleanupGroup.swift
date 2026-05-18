import Foundation

nonisolated struct ContactCleanupGroup: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let subtitle: String
    let contacts: [ContactCleanupItem]
    let recommendedKeeperID: String?
    let suggestedAction: String
    let confidence: Double

    var selectedCleanupCount: Int {
        contacts.filter { !$0.isKeeper && !$0.isProtected }.count
    }

    var recommendedKeepCount: Int {
        contacts.filter(\.isKeeper).count
    }
}
