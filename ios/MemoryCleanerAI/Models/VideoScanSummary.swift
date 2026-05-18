import Foundation

nonisolated struct VideoScanSummary: Hashable, Sendable {
    let videosScanned: Int
    let largeVideosFound: Int
    let selectedForCompressionCount: Int
    let selectedForDeletionCount: Int
    let originalStorageMB: Int
    let estimatedStorageAfterCompressionMB: Int
    let estimatedSavingsMB: Int
    let estimatedReductionPercent: Double

    static let empty = VideoScanSummary(
        videosScanned: 0,
        largeVideosFound: 0,
        selectedForCompressionCount: 0,
        selectedForDeletionCount: 0,
        originalStorageMB: 0,
        estimatedStorageAfterCompressionMB: 0,
        estimatedSavingsMB: 0,
        estimatedReductionPercent: 0
    )
}
