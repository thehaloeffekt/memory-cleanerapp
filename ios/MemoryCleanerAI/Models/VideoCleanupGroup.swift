import Foundation

nonisolated struct VideoCleanupGroup: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let subtitle: String
    let videos: [VideoCleanupItem]
    let suggestedAction: String
    let confidence: Double

    var selectedCleanupCount: Int {
        videos.filter(\.isSelectedByDefault).count
    }

    var selectedDeletionCount: Int {
        videos.filter { $0.isSelectedByDefault && $0.isRecommendedDeletion }.count
    }

    var selectedCompressionCount: Int {
        videos.filter { $0.isSelectedByDefault && !$0.isRecommendedDeletion }.count
    }
}
