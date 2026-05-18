import Foundation

nonisolated struct ContactCleanupItem: Identifiable, Hashable, Sendable {
    let id: String
    let contactIdentifier: String
    let displayName: String
    let initials: String
    let phoneNumber: String?
    let emailAddress: String?
    let organization: String?
    let detailFields: [String]
    let mergePreviewFields: [String]
    let qualityScore: Int
    let isKeeper: Bool
    let isProtected: Bool
    let badges: [String]
    let cleanupAction: String
}
