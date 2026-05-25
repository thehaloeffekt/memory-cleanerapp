import Foundation

nonisolated struct CleanerCluster: Identifiable, Hashable, Sendable {
    let id: String
    let kind: ClusterKind
    let title: String
    let subtitle: String
    let itemCount: Int
    let reclaimableMB: Int
    let confidence: Double
    let tiles: [PhotoTile]
    let photoGroups: [CleanerPhotoGroup]
    let contactGroups: [ContactCleanupGroup]
    let contactsSummary: ContactsScanSummary
    let videoGroups: [VideoCleanupGroup]
    let videoSummary: VideoScanSummary

    init(
        id: String,
        kind: ClusterKind,
        title: String,
        subtitle: String,
        itemCount: Int,
        reclaimableMB: Int,
        confidence: Double,
        tiles: [PhotoTile],
        photoGroups: [CleanerPhotoGroup] = [],
        contactGroups: [ContactCleanupGroup] = [],
        contactsSummary: ContactsScanSummary = .empty,
        videoGroups: [VideoCleanupGroup] = [],
        videoSummary: VideoScanSummary = .empty
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.subtitle = subtitle
        self.itemCount = itemCount
        self.reclaimableMB = reclaimableMB
        self.confidence = confidence
        self.tiles = tiles
        self.photoGroups = photoGroups
        self.contactGroups = contactGroups
        self.contactsSummary = contactsSummary
        self.videoGroups = videoGroups
        self.videoSummary = videoSummary
    }

}
