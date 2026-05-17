import Foundation

nonisolated struct CleanerPhotoGroup: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let subtitle: String
    let tiles: [PhotoTile]
    let recommendedKeeperID: String
    let reclaimableMB: Int
    let confidence: Double

    var selectedDeletionCount: Int {
        tiles.filter { !$0.isKeeper && !$0.isFavorite }.count
    }

    var recommendedKeepCount: Int {
        tiles.filter(\.isKeeper).count
    }
}
