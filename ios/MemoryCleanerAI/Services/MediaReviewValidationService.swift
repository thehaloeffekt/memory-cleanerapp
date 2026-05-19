@preconcurrency import AVFoundation
import Foundation
import Photos
import UIKit

nonisolated enum MediaReviewInvalidReason: String, Hashable, Sendable {
    case missingAssetID = "missing_asset_id"
    case notPhotosLibraryAsset = "not_photos_library_asset"
    case hidden = "hidden"
    case cloudOnly = "cloud_only"
    case unavailable = "unavailable"
    case permissionDenied = "permission_denied"
    case missingThumbnail = "missing_thumbnail"
    case missingPreview = "missing_preview"
    case staleURI = "stale_uri"
    case unsupportedMediaType = "unsupported_media_type"
}

nonisolated struct MediaReviewValidationResult: Hashable, Sendable {
    let isValid: Bool
    let reason: MediaReviewInvalidReason?
    let localIdentifier: String?

    static func valid(_ localIdentifier: String) -> MediaReviewValidationResult {
        MediaReviewValidationResult(isValid: true, reason: nil, localIdentifier: localIdentifier)
    }

    static func invalid(_ reason: MediaReviewInvalidReason, localIdentifier: String? = nil) -> MediaReviewValidationResult {
        MediaReviewValidationResult(isValid: false, reason: reason, localIdentifier: localIdentifier)
    }
}

/// Centralized eligibility checks for media that can safely appear in review queues.
nonisolated enum MediaReviewValidationService {
    static func validatePhotoAsset(_ asset: PHAsset) -> MediaReviewValidationResult {
        guard hasPhotoReadAccess() else { return .invalid(.permissionDenied, localIdentifier: asset.localIdentifier) }
        guard asset.mediaType == .image else { return .invalid(.unsupportedMediaType, localIdentifier: asset.localIdentifier) }
        guard isStableUserLibraryAsset(asset) else { return .invalid(.notPhotosLibraryAsset, localIdentifier: asset.localIdentifier) }
        guard !asset.isHidden else { return .invalid(.hidden, localIdentifier: asset.localIdentifier) }
        guard asset.pixelWidth > 0, asset.pixelHeight > 0 else { return .invalid(.unavailable, localIdentifier: asset.localIdentifier) }
        guard localPhotoThumbnailExists(for: asset) else { return .invalid(.missingThumbnail, localIdentifier: asset.localIdentifier) }

        let previewState = localPhotoPreviewState(for: asset)
        switch previewState {
        case .available:
            return .valid(asset.localIdentifier)
        case .cloudOnly:
            return .invalid(.cloudOnly, localIdentifier: asset.localIdentifier)
        case .missing:
            return .invalid(.missingPreview, localIdentifier: asset.localIdentifier)
        }
    }

    static func validateVideoAsset(_ asset: PHAsset) -> MediaReviewValidationResult {
        guard hasPhotoReadAccess() else { return .invalid(.permissionDenied, localIdentifier: asset.localIdentifier) }
        guard asset.mediaType == .video else { return .invalid(.unsupportedMediaType, localIdentifier: asset.localIdentifier) }
        guard isStableUserLibraryAsset(asset) else { return .invalid(.notPhotosLibraryAsset, localIdentifier: asset.localIdentifier) }
        guard !asset.isHidden else { return .invalid(.hidden, localIdentifier: asset.localIdentifier) }
        guard asset.pixelWidth > 0, asset.pixelHeight > 0, asset.duration > 0 else { return .invalid(.unavailable, localIdentifier: asset.localIdentifier) }
        guard localVideoThumbnailExists(for: asset) else { return .invalid(.missingThumbnail, localIdentifier: asset.localIdentifier) }
        guard localVideoPreviewExists(for: asset) else { return .invalid(.cloudOnly, localIdentifier: asset.localIdentifier) }
        return .valid(asset.localIdentifier)
    }

    static func reviewablePhotoIdentifiers(from identifiers: [String]) -> Set<String> {
        reviewableIdentifiers(from: identifiers, mediaType: .image) { asset in
            validatePhotoAsset(asset).isValid
        }
    }

    static func reviewableVideoIdentifiers(from identifiers: [String]) -> Set<String> {
        reviewableIdentifiers(from: identifiers, mediaType: .video) { asset in
            validateVideoAsset(asset).isValid
        }
    }

    static func invalidPhotoIdentifiers(from identifiers: [String]) -> Set<String> {
        Set(identifiers).subtracting(reviewablePhotoIdentifiers(from: identifiers))
    }

    static func invalidVideoIdentifiers(from identifiers: [String]) -> Set<String> {
        Set(identifiers).subtracting(reviewableVideoIdentifiers(from: identifiers))
    }

    private enum LocalPhotoPreviewState: Sendable {
        case available
        case cloudOnly
        case missing
    }

    private static func hasPhotoReadAccess() -> Bool {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        return status == .authorized || status == .limited
    }

    private static func isStableUserLibraryAsset(_ asset: PHAsset) -> Bool {
        !asset.localIdentifier.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && asset.sourceType.contains(.typeUserLibrary)
    }

    private static func reviewableIdentifiers(
        from identifiers: [String],
        mediaType: PHAssetMediaType,
        validator: @escaping (PHAsset) -> Bool
    ) -> Set<String> {
        let uniqueIdentifiers = Array(Set(identifiers.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }))
        guard !uniqueIdentifiers.isEmpty else { return [] }
        let result = PHAsset.fetchAssets(withLocalIdentifiers: uniqueIdentifiers, options: nil)
        var output: Set<String> = []
        result.enumerateObjects { asset, _, _ in
            guard asset.mediaType == mediaType, validator(asset) else { return }
            output.insert(asset.localIdentifier)
        }
        return output
    }

    private static func localPhotoThumbnailExists(for asset: PHAsset) -> Bool {
        requestLocalThumbnail(for: asset, targetSize: CGSize(width: 44, height: 44), contentMode: .aspectFill) != nil
            || requestLocalThumbnail(for: asset, targetSize: CGSize(width: 24, height: 24), contentMode: .aspectFill) != nil
    }

    private static func localVideoThumbnailExists(for asset: PHAsset) -> Bool {
        requestLocalThumbnail(for: asset, targetSize: CGSize(width: 64, height: 64), contentMode: .aspectFill) != nil
            || requestLocalThumbnail(for: asset, targetSize: CGSize(width: 32, height: 32), contentMode: .aspectFill) != nil
    }

    private static func requestLocalThumbnail(for asset: PHAsset, targetSize: CGSize, contentMode: PHImageContentMode) -> UIImage? {
        let options = PHImageRequestOptions()
        options.deliveryMode = .fastFormat
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = false
        options.isSynchronous = true

        var thumbnail: UIImage?
        var requiresCloudDownload = false
        PHImageManager.default().requestImage(
            for: asset,
            targetSize: targetSize,
            contentMode: contentMode,
            options: options
        ) { image, info in
            let inCloud = (info?[PHImageResultIsInCloudKey] as? Bool) == true
            if inCloud && image == nil { requiresCloudDownload = true }
            thumbnail = image
        }
        return requiresCloudDownload ? nil : thumbnail
    }

    private static func localPhotoPreviewState(for asset: PHAsset) -> LocalPhotoPreviewState {
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.resizeMode = .none
        options.isNetworkAccessAllowed = false
        options.isSynchronous = true

        var didReceiveData = false
        var requiresCloudDownload = false
        PHImageManager.default().requestImageDataAndOrientation(for: asset, options: options) { data, _, _, info in
            if data != nil { didReceiveData = true }
            let inCloud = (info?[PHImageResultIsInCloudKey] as? Bool) == true
            if inCloud && data == nil { requiresCloudDownload = true }
        }

        if didReceiveData { return .available }
        return requiresCloudDownload ? .cloudOnly : .missing
    }

    private static func localVideoPreviewExists(for asset: PHAsset) -> Bool {
        let options = PHVideoRequestOptions()
        options.deliveryMode = .mediumQualityFormat
        options.isNetworkAccessAllowed = false

        let semaphore = DispatchSemaphore(value: 0)
        var isAvailable = false
        let requestID = PHImageManager.default().requestAVAsset(forVideo: asset, options: options) { avAsset, _, info in
            let inCloud = (info?[PHImageResultIsInCloudKey] as? Bool) == true
            let error = info?[PHImageErrorKey] as? Error
            isAvailable = avAsset != nil && !inCloud && error == nil
            semaphore.signal()
        }

        let waitResult = semaphore.wait(timeout: .now() + 2.0)
        if waitResult == .timedOut {
            PHImageManager.default().cancelImageRequest(requestID)
            return false
        }
        return isAvailable
    }
}
