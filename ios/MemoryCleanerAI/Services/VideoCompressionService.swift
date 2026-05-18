@preconcurrency import AVFoundation
import Foundation
import Photos

nonisolated enum VideoCompressionStage: String, Hashable, Sendable {
    case preparingVideo
    case compressingVideo
    case savingToPhotos
    case verifyingSavedVideo
    case complete

    var title: String {
        switch self {
        case .preparingVideo:
            return "Preparing video..."
        case .compressingVideo:
            return "Compressing video..."
        case .savingToPhotos:
            return "Saving compressed video to Photos..."
        case .verifyingSavedVideo:
            return "Verifying saved video..."
        case .complete:
            return "Compression complete"
        }
    }

    var detail: String {
        switch self {
        case .preparingVideo:
            return "Loading the original video and checking the selected quality."
        case .compressingVideo:
            return "Optimizing video quality and reducing file size."
        case .savingToPhotos:
            return "The compressed copy is being written to your Photos library."
        case .verifyingSavedVideo:
            return "Confirming the compressed video is available in Photos."
        case .complete:
            return "Compressed video saved to Photos."
        }
    }
}

nonisolated struct VideoCompressionProgress: Hashable, Sendable {
    let stage: VideoCompressionStage
    let fraction: Double
    let isEstimated: Bool

    var clampedFraction: Double {
        min(1.0, max(0.0, fraction))
    }

    var percentText: String {
        clampedFraction.formatted(.percent.precision(.fractionLength(0)))
    }
}

nonisolated struct SavedCompressedVideoResult: Identifiable, Hashable, Sendable {
    let id: String
    let originalVideo: VideoCleanupItem
    let compressionLevel: VideoCompressionLevel
    let compressedAssetIdentifier: String?
    let compressedSizeMB: Int
    let compressedResolution: String
    let compressedFrameRate: String
    let outputURL: URL?

    var storageSavedMB: Int {
        max(0, originalVideo.originalSizeMB - compressedSizeMB)
    }
}

nonisolated enum VideoCompressionFailure: LocalizedError, Sendable {
    case photoAccessDenied
    case assetNotFound
    case avAssetUnavailable
    case exportPresetUnavailable
    case exportFailed
    case saveToPhotosFailed
    case originalDeleteFailed

    var errorDescription: String? {
        switch self {
        case .photoAccessDenied:
            return "Photos access is needed to save compressed videos."
        case .assetNotFound:
            return "The original video could not be found in Photos."
        case .avAssetUnavailable:
            return "The video file could not be loaded. It may still be downloading from iCloud."
        case .exportPresetUnavailable:
            return "This video cannot be compressed with the selected quality level."
        case .exportFailed:
            return "Compression failed. Please try again."
        case .saveToPhotosFailed:
            return "The compressed video could not be saved to Photos."
        case .originalDeleteFailed:
            return "The original video could not be moved to Recently Deleted."
        }
    }
}

nonisolated enum VideoCompressionService {
    static func compressedResolution(for video: VideoCleanupItem, level: VideoCompressionLevel) -> String {
        switch level {
        case .low:
            return video.resolutionLabel.localizedCaseInsensitiveContains("4K") ? "1080p" : video.resolutionLabel
        case .balanced:
            if video.resolutionLabel.localizedCaseInsensitiveContains("4K") { return "1080p" }
            if video.resolutionLabel.localizedCaseInsensitiveContains("1080") { return "720p" }
            return video.resolutionLabel
        case .high:
            if video.resolutionLabel.localizedCaseInsensitiveContains("4K") || video.resolutionLabel.localizedCaseInsensitiveContains("1080") { return "720p" }
            return "540p"
        }
    }

    static func estimatedCompressedSizeMB(for video: VideoCleanupItem, level: VideoCompressionLevel) -> Int {
        let resolutionBoost = video.badges.contains("4K Video") ? 0.82 : 1.0
        return max(1, Int((Double(video.originalSizeMB) * level.ratio * resolutionBoost).rounded()))
    }

    static func compressAndSave(
        video: VideoCleanupItem,
        level: VideoCompressionLevel,
        progressHandler: (@Sendable (VideoCompressionProgress) async -> Void)? = nil
    ) async throws -> SavedCompressedVideoResult {
        await emit(VideoCompressionProgress(stage: .preparingVideo, fraction: 0.0, isEstimated: false), to: progressHandler)
        try await ensurePhotoWriteAccess()
        guard let asset = fetchVideoAsset(identifier: video.assetIdentifier) else { throw VideoCompressionFailure.assetNotFound }
        await emit(VideoCompressionProgress(stage: .preparingVideo, fraction: 0.05, isEstimated: false), to: progressHandler)
        let avAsset = try await requestAVAsset(for: asset)
        let preset = try bestPreset(for: avAsset, video: video, level: level)
        let outputURL = temporaryOutputURL(for: video)
        try removeFileIfNeeded(at: outputURL)
        try await export(asset: avAsset, preset: preset, outputURL: outputURL, progressHandler: progressHandler)
        let compressedSize = fileSizeMB(at: outputURL) ?? estimatedCompressedSizeMB(for: video, level: level)
        await emit(VideoCompressionProgress(stage: .savingToPhotos, fraction: 0.91, isEstimated: true), to: progressHandler)
        let compressedAssetIdentifier = try await saveVideoToPhotos(outputURL: outputURL)
        await emit(VideoCompressionProgress(stage: .verifyingSavedVideo, fraction: 0.97, isEstimated: true), to: progressHandler)
        try await verifySavedAsset(localIdentifier: compressedAssetIdentifier)
        await emit(VideoCompressionProgress(stage: .complete, fraction: 1.0, isEstimated: false), to: progressHandler)
        try? FileManager.default.removeItem(at: outputURL)

        return SavedCompressedVideoResult(
            id: "compressed-\(video.id)-\(Int(Date().timeIntervalSince1970))",
            originalVideo: video,
            compressionLevel: level,
            compressedAssetIdentifier: compressedAssetIdentifier,
            compressedSizeMB: compressedSize,
            compressedResolution: compressedResolution(for: video, level: level),
            compressedFrameRate: video.frameRateLabel,
            outputURL: nil
        )
    }

    static func moveOriginalToRecentlyDeleted(video: VideoCleanupItem) async throws {
        try await ensurePhotoWriteAccess()
        guard let asset = fetchVideoAsset(identifier: video.assetIdentifier) else { throw VideoCompressionFailure.assetNotFound }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets([asset] as NSArray)
            } completionHandler: { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: VideoCompressionFailure.originalDeleteFailed)
                }
            }
        }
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
            guard newStatus == .authorized || newStatus == .limited else { throw VideoCompressionFailure.photoAccessDenied }
        default:
            throw VideoCompressionFailure.photoAccessDenied
        }
    }

    private static func fetchVideoAsset(identifier: String) -> PHAsset? {
        PHAsset.fetchAssets(withLocalIdentifiers: [identifier], options: nil).firstObject
    }

    private static func requestAVAsset(for asset: PHAsset) async throws -> AVAsset {
        let options = PHVideoRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true

        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<AVAsset, Error>) in
            PHImageManager.default().requestAVAsset(forVideo: asset, options: options) { avAsset, _, info in
                if let error = info?[PHImageErrorKey] as? Error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let avAsset else {
                    continuation.resume(throwing: VideoCompressionFailure.avAssetUnavailable)
                    return
                }
                continuation.resume(returning: avAsset)
            }
        }
    }

    private static func bestPreset(for asset: AVAsset, video: VideoCleanupItem, level: VideoCompressionLevel) throws -> String {
        let compatible = AVAssetExportSession.exportPresets(compatibleWith: asset)
        let candidates: [String]
        switch level {
        case .low:
            candidates = video.resolutionLabel.localizedCaseInsensitiveContains("4K") ? [AVAssetExportPreset1920x1080, AVAssetExportPresetHighestQuality, AVAssetExportPreset1280x720] : [AVAssetExportPresetHighestQuality, AVAssetExportPreset1920x1080, AVAssetExportPreset1280x720]
        case .balanced:
            candidates = video.resolutionLabel.localizedCaseInsensitiveContains("4K") ? [AVAssetExportPreset1920x1080, AVAssetExportPreset1280x720, AVAssetExportPresetHighestQuality] : [AVAssetExportPreset1280x720, AVAssetExportPreset1920x1080, AVAssetExportPresetHighestQuality]
        case .high:
            candidates = [AVAssetExportPreset960x540, AVAssetExportPreset1280x720, AVAssetExportPreset1920x1080]
        }
        guard let preset = candidates.first(where: { compatible.contains($0) }) else { throw VideoCompressionFailure.exportPresetUnavailable }
        return preset
    }

    private static func temporaryOutputURL(for video: VideoCleanupItem) -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("MemoryCleanerAI-\(video.id.replacingOccurrences(of: "/", with: "-"))-\(UUID().uuidString)")
            .appendingPathExtension("mp4")
    }

    private static func removeFileIfNeeded(at url: URL) throws {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }

    private static func export(
        asset: AVAsset,
        preset: String,
        outputURL: URL,
        progressHandler: (@Sendable (VideoCompressionProgress) async -> Void)?
    ) async throws {
        guard let session = AVAssetExportSession(asset: asset, presetName: preset) else { throw VideoCompressionFailure.exportPresetUnavailable }
        session.outputURL = outputURL
        session.outputFileType = .mp4
        session.shouldOptimizeForNetworkUse = true

        await emit(VideoCompressionProgress(stage: .compressingVideo, fraction: 0.08, isEstimated: false), to: progressHandler)
        let progressTask = Task {
            while !Task.isCancelled {
                let exportProgress = Double(session.progress)
                await emit(
                    VideoCompressionProgress(
                        stage: .compressingVideo,
                        fraction: 0.08 + (0.80 * exportProgress),
                        isEstimated: false
                    ),
                    to: progressHandler
                )
                if exportProgress >= 0.999 { break }
                try? await Task.sleep(for: .milliseconds(180))
            }
        }

        do {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                session.exportAsynchronously {
                    switch session.status {
                    case .completed:
                        continuation.resume()
                    case .failed, .cancelled:
                        continuation.resume(throwing: session.error ?? VideoCompressionFailure.exportFailed)
                    default:
                        continuation.resume(throwing: VideoCompressionFailure.exportFailed)
                    }
                }
            }
            progressTask.cancel()
            await emit(VideoCompressionProgress(stage: .compressingVideo, fraction: 0.90, isEstimated: false), to: progressHandler)
        } catch {
            progressTask.cancel()
            throw error
        }
    }

    private static func emit(
        _ progress: VideoCompressionProgress,
        to handler: (@Sendable (VideoCompressionProgress) async -> Void)?
    ) async {
        await handler?(progress)
    }

    private static func saveVideoToPhotos(outputURL: URL) async throws -> String? {
        var localIdentifier: String?
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                let request = PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: outputURL)
                localIdentifier = request?.placeholderForCreatedAsset?.localIdentifier
            } completionHandler: { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: VideoCompressionFailure.saveToPhotosFailed)
                }
            }
        }
        return localIdentifier
    }

    private static func verifySavedAsset(localIdentifier: String?) async throws {
        guard let localIdentifier else { return }
        if PHAsset.fetchAssets(withLocalIdentifiers: [localIdentifier], options: nil).firstObject != nil { return }
        try await Task.sleep(for: .milliseconds(300))
        guard PHAsset.fetchAssets(withLocalIdentifiers: [localIdentifier], options: nil).firstObject != nil else {
            throw VideoCompressionFailure.saveToPhotosFailed
        }
    }

    private static func fileSizeMB(at url: URL) -> Int? {
        guard let values = try? url.resourceValues(forKeys: [.fileSizeKey]), let bytes = values.fileSize, bytes > 0 else { return nil }
        return max(1, Int((Double(bytes) / 1_048_576.0).rounded(.up)))
    }
}
