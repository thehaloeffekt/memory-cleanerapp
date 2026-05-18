import Foundation

nonisolated struct MediaReviewSkipSummary: Hashable, Sendable {
    let unavailablePhotoCount: Int
    let unavailableVideoCount: Int

    static let empty = MediaReviewSkipSummary(unavailablePhotoCount: 0, unavailableVideoCount: 0)

    var hasSkippedItems: Bool {
        unavailablePhotoCount > 0 || unavailableVideoCount > 0
    }

    var totalCount: Int {
        unavailablePhotoCount + unavailableVideoCount
    }

    var summaryText: String {
        var parts: [String] = []
        if unavailablePhotoCount > 0 {
            parts.append("\(unavailablePhotoCount.compactCountFormatted) \(unavailablePhotoCount == 1 ? "photo" : "photos")")
        }
        if unavailableVideoCount > 0 {
            parts.append("\(unavailableVideoCount.compactCountFormatted) \(unavailableVideoCount == 1 ? "video" : "videos")")
        }
        return parts.joined(separator: ", ")
    }
}
