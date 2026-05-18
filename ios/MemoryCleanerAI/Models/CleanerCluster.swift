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

    static let samples: [CleanerCluster] = [
        CleanerCluster(
            id: "duplicates-weekend",
            kind: .duplicates,
            title: "Exact Duplicates",
            subtitle: "AI found repeated saves and shared copies",
            itemCount: 438,
            reclaimableMB: 3180,
            confidence: 0.98,
            tiles: PhotoTile.makeSet(prefix: "dupe", symbols: ["photo.fill", "photo.on.rectangle.angled", "camera.fill", "person.crop.square.fill", "sparkles"], keeperIndex: 0)
        ),
        CleanerCluster(
            id: "similar-bursts",
            kind: .similar,
            title: "Similar shots",
            subtitle: "Keep the sharpest frame from each moment",
            itemCount: 812,
            reclaimableMB: 5240,
            confidence: 0.91,
            tiles: PhotoTile.makeSet(prefix: "similar", symbols: ["person.2.crop.square.stack.fill", "camera.aperture", "sun.horizon.fill", "leaf.fill", "figure.walk"], keeperIndex: 1)
        ),
        CleanerCluster(
            id: "screenshots-old",
            kind: .screenshots,
            title: "Screenshot pileup",
            subtitle: "Receipts, confirmations, and old captures",
            itemCount: 1294,
            reclaimableMB: 1680,
            confidence: 0.95,
            tiles: PhotoTile.makeSet(prefix: "shot", symbols: ["doc.text.image.fill", "iphone.gen3", "rectangle.on.rectangle", "checklist", "calendar.badge.exclamationmark"], keeperIndex: 4)
        ),
        CleanerCluster(
            id: "blurry-low-quality",
            kind: .blurry,
            title: "Blurry photos",
            subtitle: "Low-focus frames safe to review first",
            itemCount: 126,
            reclaimableMB: 940,
            confidence: 0.86,
            tiles: PhotoTile.makeSet(prefix: "blur", symbols: ["camera.macro", "moon.stars.fill", "face.smiling.inverse", "car.fill", "pawprint.fill"], keeperIndex: 2)
        ),
        CleanerCluster(
            id: "heavy-videos",
            kind: .videos,
            title: "Large videos",
            subtitle: "Long clips taking the most storage",
            itemCount: 37,
            reclaimableMB: 4170,
            confidence: 0.89,
            tiles: PhotoTile.makeSet(prefix: "video", symbols: ["video.fill", "play.rectangle.fill", "film.stack.fill", "waveform", "livephoto"], keeperIndex: 3)
        ),
        CleanerCluster(
            id: "duplicate-contacts",
            kind: .contacts,
            title: "Duplicate Contacts",
            subtitle: "Find duplicate contact cards that can be safely merged",
            itemCount: 0,
            reclaimableMB: 0,
            confidence: 0.0,
            tiles: PhotoTile.makeSet(prefix: "contacts", symbols: ["person.2.fill", "phone.fill", "envelope.fill", "person.crop.circle.badge.checkmark", "checkmark.shield.fill"], keeperIndex: 3)
        )
    ]
}
