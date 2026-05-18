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
    let recordedDateText: String
    let recordedTimeText: String
    let locationText: String
    let locationShortText: String
    let locationSortKey: String
    let rawCoordinatesText: String?
    let locationLatitude: Double?
    let locationLongitude: Double?
    let fileTypeLabel: String
    let isSelectedByDefault: Bool
    let isFavorite: Bool
    let isProtected: Bool
    let isRecommendedDeletion: Bool
    let badges: [String]
    let cleanupAction: String
    let creationTime: TimeInterval
    let hasLocation: Bool

    var balancedSavingsMB: Int {
        max(0, originalSizeMB - balancedCompressedSizeMB)
    }

    var resolutionSortRank: Int {
        if resolutionLabel.localizedCaseInsensitiveContains("4K") { return 4 }
        if resolutionLabel.localizedCaseInsensitiveContains("1080") { return 3 }
        if resolutionLabel.localizedCaseInsensitiveContains("720") { return 2 }
        return 1
    }
}
