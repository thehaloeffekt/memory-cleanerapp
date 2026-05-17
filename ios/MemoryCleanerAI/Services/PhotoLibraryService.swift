import Foundation
import Photos

nonisolated enum PhotoLibraryService {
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
