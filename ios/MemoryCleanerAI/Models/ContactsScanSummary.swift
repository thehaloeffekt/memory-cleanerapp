import Foundation

nonisolated struct ContactsScanSummary: Hashable, Sendable {
    let duplicateGroupCount: Int
    let contactsReviewed: Int
    let recommendedMergeCount: Int
    let incompleteContactCount: Int
    let emptyContactCount: Int
    let cleanupActionCount: Int

    static let empty = ContactsScanSummary(
        duplicateGroupCount: 0,
        contactsReviewed: 0,
        recommendedMergeCount: 0,
        incompleteContactCount: 0,
        emptyContactCount: 0,
        cleanupActionCount: 0
    )
}
