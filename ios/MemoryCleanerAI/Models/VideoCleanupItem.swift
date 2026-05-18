import Foundation

nonisolated struct VideoCleanupItem: Identifiable, Hashable, Sendable {
    let id: String
    let assetIdentifier: String
    let displayTitle: String
    let durationText: String
    let durationSeconds: Double
    let originalSizeMB: Int
    let balancedCompressedSizeMB: Int
    let resolutionLabel: String
    let frameRateLabel: String
    let createdAtText: String
    let isSelectedByDefault: Bool
    let isFavorite: Bool
    let isProtected: Bool
    let isRecommendedDeletion: Bool
    let badges: [String]
    let cleanupAction: String

    var balancedSavingsMB: Int {
        max(0, originalSizeMB - balancedCompressedSizeMB)
    }
}
