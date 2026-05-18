import Foundation

nonisolated struct CompressedVideoRecord: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let originalAssetIdentifier: String
    let compressedAssetIdentifier: String?
    let displayTitle: String
    let durationText: String
    let originalRecordedDateText: String
    let compressedDate: Date
    let originalSizeMB: Int
    let compressedSizeMB: Int
    let storageSavedMB: Int
    let originalResolution: String
    let compressedResolution: String
    let originalFrameRate: String
    let compressedFrameRate: String
    let originalStillAvailable: Bool
    let originalMovedToRecentlyDeleted: Bool

    var statusText: String {
        if originalMovedToRecentlyDeleted { return "Original in Recently Deleted" }
        if originalStillAvailable { return "Original Still Kept" }
        return "Compressed Copy Only"
    }
}
