import Foundation
import Photos
import UIKit

nonisolated enum PhotoLibraryService {
    @MainActor static let thumbnailCachingManager = PHCachingImageManager()

    static func currentAccess() -> PhotoLibraryAccess {
        map(PHPhotoLibrary.authorizationStatus(for: .readWrite))
    }

    static func requestAccess() async -> PhotoLibraryAccess {
        await withCheckedContinuation { continuation in
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
                continuation.resume(returning: map(status))
            }
        }
    }

    static func makeSnapshot() -> PhotoLibrarySnapshot {
        let imageCount = PHAsset.fetchAssets(with: .image, options: nil).count
        let videoCount = PHAsset.fetchAssets(with: .video, options: nil).count
        let screenshotOptions = PHFetchOptions()
        screenshotOptions.predicate = NSPredicate(format: "(mediaSubtype & %d) != 0", PHAssetMediaSubtype.photoScreenshot.rawValue)
        let screenshotCount = PHAsset.fetchAssets(with: .image, options: screenshotOptions).count
        let estimatedStorageInMB = max(480, (imageCount * 3) + (videoCount * 42) + (screenshotCount * 2))

        return PhotoLibrarySnapshot(
            imageCount: max(imageCount, PhotoLibrarySnapshot.demo.imageCount),
            screenshotCount: max(screenshotCount, PhotoLibrarySnapshot.demo.screenshotCount),
            estimatedStorageInMB: max(estimatedStorageInMB, PhotoLibrarySnapshot.demo.estimatedStorageInMB)
        )
    }

    static func makeSnapshotAsync() async -> PhotoLibrarySnapshot {
        await Task.detached(priority: .userInitiated) {
            makeSnapshot()
        }.value
    }

    static func makeLiveClusters(from clusters: [CleanerCluster]) -> [CleanerCluster] {
        clusters.map { cluster in
            let assetIdentifiers = previewAssetIdentifiers(for: cluster.kind, limit: cluster.tiles.count)
            guard !assetIdentifiers.isEmpty else { return cluster }

            let liveTiles = cluster.tiles.enumerated().map { index, tile in
                PhotoTile(
                    id: tile.id,
                    symbolName: tile.symbolName,
                    qualityScore: tile.qualityScore,
                    isKeeper: tile.isKeeper,
                    assetIdentifier: assetIdentifiers[safe: index]
                )
            }

            return CleanerCluster(
                id: cluster.id,
                kind: cluster.kind,
                title: cluster.title,
                subtitle: cluster.subtitle,
                itemCount: cluster.itemCount,
                reclaimableMB: cluster.reclaimableMB,
                confidence: cluster.confidence,
                tiles: liveTiles
            )
        }
    }

    static func makeLiveClustersAsync(from clusters: [CleanerCluster]) async -> [CleanerCluster] {
        await Task.detached(priority: .userInitiated) {
            makeLiveClusters(from: clusters)
        }.value
    }

    @MainActor
    static func preheatThumbnails(for clusters: [CleanerCluster]) {
        let identifiers = clusters.flatMap { cluster in
            cluster.tiles.compactMap(\.assetIdentifier)
        }
        guard !identifiers.isEmpty else { return }

        let assets = PHAsset.fetchAssets(withLocalIdentifiers: identifiers, options: nil)
        var preheatedAssets: [PHAsset] = []
        preheatedAssets.reserveCapacity(identifiers.count)
        assets.enumerateObjects { asset, _, _ in
            preheatedAssets.append(asset)
        }

        guard !preheatedAssets.isEmpty else { return }

        let scale = UIScreen.main.scale
        let targetSize = CGSize(width: 122 * scale, height: 158 * scale)
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        options.isSynchronous = false

        thumbnailCachingManager.startCachingImages(
            for: preheatedAssets,
            targetSize: targetSize,
            contentMode: .aspectFill,
            options: options
        )
    }

    private static func previewAssetIdentifiers(for kind: ClusterKind, limit: Int) -> [String] {
        switch kind {
        case .duplicates:
            fetchAssetIdentifiers(mediaType: .image, limit: limit, offset: 0)
        case .similar:
            fetchAssetIdentifiers(mediaType: .image, limit: limit, offset: 5)
        case .screenshots:
            fetchAssetIdentifiers(
                mediaType: .image,
                predicate: NSPredicate(format: "(mediaSubtype & %d) != 0", PHAssetMediaSubtype.photoScreenshot.rawValue),
                limit: limit,
                offset: 0
            )
        case .blurry:
            fetchAssetIdentifiers(mediaType: .image, limit: limit, offset: 10)
        case .videos:
            fetchAssetIdentifiers(mediaType: .video, limit: limit, offset: 0)
        }
    }

    private static func fetchAssetIdentifiers(
        mediaType: PHAssetMediaType,
        predicate: NSPredicate? = nil,
        limit: Int,
        offset: Int
    ) -> [String] {
        guard limit > 0 else { return [] }

        let options = PHFetchOptions()
        options.fetchLimit = limit + offset
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.predicate = predicate

        let result = PHAsset.fetchAssets(with: mediaType, options: options)
        var identifiers: [String] = []
        identifiers.reserveCapacity(limit)

        result.enumerateObjects { asset, index, stop in
            guard index >= offset else { return }
            identifiers.append(asset.localIdentifier)

            if identifiers.count >= limit {
                stop.pointee = true
            }
        }

        return identifiers
    }

    private static func map(_ status: PHAuthorizationStatus) -> PhotoLibraryAccess {
        switch status {
        case .notDetermined:
            .notDetermined
        case .restricted:
            .restricted
        case .denied:
            .denied
        case .authorized:
            .authorized
        case .limited:
            .limited
        @unknown default:
            .unknown
        }
    }
}

nonisolated private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
