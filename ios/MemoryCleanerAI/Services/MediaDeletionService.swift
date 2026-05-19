import Foundation
import Photos

nonisolated enum MediaDeletionMediaType: String, Hashable, Sendable {
    case photo
    case video

    var photoKitType: PHAssetMediaType {
        switch self {
        case .photo:
            return .image
        case .video:
            return .video
        }
    }
}

nonisolated struct MediaDeletionTarget: Identifiable, Hashable, Sendable {
    let id: String
    let localIdentifier: String
    let mediaType: MediaDeletionMediaType

    init(localIdentifier: String, mediaType: MediaDeletionMediaType) {
        self.id = localIdentifier
        self.localIdentifier = localIdentifier
        self.mediaType = mediaType
    }
}

nonisolated struct MediaDeletionResult: Hashable, Sendable {
    let requestedTargets: [MediaDeletionTarget]
    let deletedTargets: [MediaDeletionTarget]
    let failedTargets: [MediaDeletionTarget]

    var requestedCount: Int { requestedTargets.count }
    var deletedCount: Int { deletedTargets.count }
    var failedCount: Int { failedTargets.count }
    var didDeleteAllRequestedItems: Bool { deletedCount == requestedCount && failedTargets.isEmpty }
}

nonisolated enum MediaDeletionFailure: LocalizedError, Sendable {
    case photoAccessDenied
    case noValidAssetIdentifiers
    case noAssetsAvailable
    case systemDeleteFailed

    var errorDescription: String? {
        switch self {
        case .photoAccessDenied:
            return "Memory Cleaner AI needs permission to delete photos and videos from your Photos library. Update Photos permission to continue."
        case .noValidAssetIdentifiers:
            return "These items could not be deleted because their Photos library asset IDs were missing or invalid."
        case .noAssetsAvailable:
            return "These items could not be found in your Photos library. They may have already been deleted, moved, or made unavailable."
        case .systemDeleteFailed:
            return "The system delete request did not complete. Your photos and videos were not changed."
        }
    }
}

nonisolated enum MediaDeletionService {
    static func moveToRecentlyDeleted(targets: [MediaDeletionTarget]) async throws -> MediaDeletionResult {
        let uniqueTargets = uniqueValidTargets(from: targets)
        guard !uniqueTargets.isEmpty else { throw MediaDeletionFailure.noValidAssetIdentifiers }
        try await ensurePhotoWriteAccess()

        #if DEBUG
        print("[MediaDeletionService] Requesting Photos deletion for \(uniqueTargets.count) assets: \(uniqueTargets.map { "\($0.mediaType.rawValue):\($0.localIdentifier)" })")
        #endif

        let fetchResult = PHAsset.fetchAssets(withLocalIdentifiers: uniqueTargets.map(\.localIdentifier), options: nil)
        var assetsByIdentifier: [String: PHAsset] = [:]
        fetchResult.enumerateObjects { asset, _, _ in
            assetsByIdentifier[asset.localIdentifier] = asset
        }

        let availableTargets = uniqueTargets.filter { target in
            guard let asset = assetsByIdentifier[target.localIdentifier] else { return false }
            guard asset.mediaType == target.mediaType.photoKitType else { return false }
            switch target.mediaType {
            case .photo:
                return MediaReviewValidationService.validatePhotoAsset(asset).isValid
            case .video:
                return MediaReviewValidationService.validateVideoAsset(asset).isValid
            }
        }
        var failedTargets = uniqueTargets.filter { target in
            !availableTargets.contains(where: { $0.localIdentifier == target.localIdentifier })
        }

        guard !availableTargets.isEmpty else {
            #if DEBUG
            print("[MediaDeletionService] No matching assets available. Failed IDs: \(failedTargets.map(\.localIdentifier))")
            #endif
            return MediaDeletionResult(requestedTargets: uniqueTargets, deletedTargets: [], failedTargets: failedTargets)
        }

        let assetsToDelete = availableTargets.compactMap { assetsByIdentifier[$0.localIdentifier] }
        try await performPhotoKitDelete(assets: assetsToDelete)

        let deletedTargets = await verifyDeletedTargets(availableTargets)
        let deletedIDs = Set(deletedTargets.map(\.localIdentifier))
        failedTargets.append(contentsOf: availableTargets.filter { !deletedIDs.contains($0.localIdentifier) })

        #if DEBUG
        print("[MediaDeletionService] Delete result. Deleted: \(deletedTargets.map(\.localIdentifier)); failed: \(failedTargets.map(\.localIdentifier))")
        #endif

        return MediaDeletionResult(
            requestedTargets: uniqueTargets,
            deletedTargets: deletedTargets,
            failedTargets: uniqueValidTargets(from: failedTargets)
        )
    }

    static func canMoveToRecentlyDeleted() -> Bool {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        return status == .authorized || status == .limited
    }

    private static func ensurePhotoWriteAccess() async throws {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        switch status {
        case .authorized, .limited:
            return
        case .notDetermined:
            let newStatus = await withCheckedContinuation { (continuation: CheckedContinuation<PHAuthorizationStatus, Never>) in
                PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
                    continuation.resume(returning: status)
                }
            }
            guard newStatus == .authorized || newStatus == .limited else { throw MediaDeletionFailure.photoAccessDenied }
        default:
            throw MediaDeletionFailure.photoAccessDenied
        }
    }

    private static func performPhotoKitDelete(assets: [PHAsset]) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(assets as NSArray)
            } completionHandler: { success, error in
                if let error {
                    #if DEBUG
                    print("[MediaDeletionService] Photos delete API error: \(error.localizedDescription)")
                    #endif
                    continuation.resume(throwing: error)
                } else if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: MediaDeletionFailure.systemDeleteFailed)
                }
            }
        }
    }

    private static func verifyDeletedTargets(_ targets: [MediaDeletionTarget]) async -> [MediaDeletionTarget] {
        let identifiers = targets.map(\.localIdentifier)
        let stillPresentImmediately = existingAssetIdentifiers(from: identifiers)
        guard !stillPresentImmediately.isEmpty else { return targets }

        try? await Task.sleep(for: .milliseconds(450))
        let stillPresentAfterRefresh = existingAssetIdentifiers(from: identifiers)
        return targets.filter { !stillPresentAfterRefresh.contains($0.localIdentifier) }
    }

    private static func existingAssetIdentifiers(from identifiers: [String]) -> Set<String> {
        guard !identifiers.isEmpty else { return [] }
        let result = PHAsset.fetchAssets(withLocalIdentifiers: identifiers, options: nil)
        var existing: Set<String> = []
        result.enumerateObjects { asset, _, _ in
            existing.insert(asset.localIdentifier)
        }
        return existing
    }

    private static func uniqueValidTargets(from targets: [MediaDeletionTarget]) -> [MediaDeletionTarget] {
        var seen: Set<String> = []
        var output: [MediaDeletionTarget] = []
        output.reserveCapacity(targets.count)
        for target in targets {
            let trimmedIdentifier = target.localIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedIdentifier.isEmpty else { continue }
            let key = "\(target.mediaType.rawValue)-\(trimmedIdentifier)"
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            output.append(MediaDeletionTarget(localIdentifier: trimmedIdentifier, mediaType: target.mediaType))
        }
        return output
    }
}
