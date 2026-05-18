import Foundation
import Photos
import UIKit

nonisolated enum VideoLibraryService {
    static func scanAllVideos(
        progressHandler: @escaping @MainActor @Sendable (VideoScanProgress) -> Void
    ) async -> VideoScanResult {
        await progressHandler(VideoScanProgress(stage: .readingLibrary, scannedCount: 0, totalCount: 0, progress: 0.04))

        return await Task.detached(priority: .userInitiated) {
            let assets = fetchAllVideoAssets()
            let totalCount = assets.count
            await progressHandler(VideoScanProgress(stage: .readingLibrary, scannedCount: 0, totalCount: totalCount, progress: 0.10))

            var infos: [VideoAssetInfo] = []
            infos.reserveCapacity(totalCount)
            var skippedUnavailableCount = 0
            let progressStep = max(1, totalCount / 90)

            for (index, asset) in assets.enumerated() {
                if Task.isCancelled { break }
                guard isVideoAssetDisplayable(asset) else {
                    skippedUnavailableCount += 1
                    continue
                }
                infos.append(VideoAssetInfo(asset: asset, sourceIndex: index))

                if index % progressStep == 0 || index == totalCount - 1 {
                    let scannedCount = index + 1
                    let fraction = 0.10 + (Double(scannedCount) / Double(max(totalCount, 1)) * 0.44)
                    await progressHandler(
                        VideoScanProgress(
                            stage: .findingLargeVideos,
                            scannedCount: scannedCount,
                            totalCount: totalCount,
                            progress: min(0.54, fraction)
                        )
                    )
                }
            }

            await progressHandler(VideoScanProgress(stage: .checkingDuration, scannedCount: infos.count, totalCount: totalCount, progress: 0.64))
            let groups = makeGroupedRecommendations(from: infos)
            await progressHandler(VideoScanProgress(stage: .estimatingCompression, scannedCount: infos.count, totalCount: totalCount, progress: 0.82))
            let summary = makeSummary(from: infos, groups: groups)
            await progressHandler(VideoScanProgress(stage: .preparingRecommendations, scannedCount: infos.count, totalCount: totalCount, progress: 1.0))

            return VideoScanResult(summary: summary, groups: groups, skippedUnavailableCount: skippedUnavailableCount)
        }.value
    }

    static func accessibleVideoIDs(from videos: [VideoCleanupItem]) -> Set<String> {
        let accessibleIdentifiers = accessibleVideoIdentifiers(from: videos.map(\.assetIdentifier))
        return Set(videos.compactMap { accessibleIdentifiers.contains($0.assetIdentifier) ? $0.id : nil })
    }

    static func accessibleVideoIdentifiers(from identifiers: [String]) -> Set<String> {
        guard !identifiers.isEmpty else { return [] }
        let result = PHAsset.fetchAssets(withLocalIdentifiers: identifiers, options: nil)
        var accessibleIdentifiers: Set<String> = []
        result.enumerateObjects { asset, _, _ in
            guard asset.mediaType == .video, isVideoAssetDisplayable(asset) else { return }
            accessibleIdentifiers.insert(asset.localIdentifier)
        }
        return accessibleIdentifiers
    }

    static func makeCluster(from result: VideoScanResult, access: PhotoLibraryAccess) -> CleanerCluster {
        guard access.canRead else {
            return CleanerCluster(
                id: "heavy-videos",
                kind: .videos,
                title: "Large videos",
                subtitle: access.displayMessage,
                itemCount: 0,
                reclaimableMB: 0,
                confidence: 0,
                tiles: PhotoTile.makeSet(prefix: "video-permission", symbols: ["video.badge.exclamationmark", "gearshape.fill", "lock.fill"], keeperIndex: 0),
                videoGroups: [],
                videoSummary: .empty
            )
        }

        let previewTiles = Array(result.groups.flatMap { group in
            group.videos.prefix(2).map { video in
                PhotoTile(
                    id: video.id,
                    symbolName: "play.rectangle.fill",
                    qualityScore: video.isFavorite ? 100 : 76,
                    isKeeper: !video.isSelectedByDefault,
                    assetIdentifier: video.assetIdentifier,
                    estimatedSizeMB: video.balancedSavingsMB,
                    isFavorite: video.isFavorite,
                    isScreenshot: false,
                    isEdited: video.badges.contains("Edited"),
                    isLowerQuality: false,
                    primaryBadge: video.cleanupAction,
                    creationTime: video.creationTime,
                    hasLocation: video.hasLocation,
                    locationLatitude: video.locationLatitude,
                    locationLongitude: video.locationLongitude
                )
            }
        }.prefix(5))

        return CleanerCluster(
            id: "heavy-videos",
            kind: .videos,
            title: "Large videos",
            subtitle: result.groups.isEmpty ? "No available videos found" : "\(result.summary.videosScanned) accessible videos ready for full review",
            itemCount: result.summary.videosScanned,
            reclaimableMB: result.summary.estimatedSavingsMB,
            confidence: result.groups.isEmpty ? 0 : 0.89,
            tiles: previewTiles.isEmpty ? PhotoTile.makeSet(prefix: "video-empty", symbols: ["video.fill", "checkmark.seal.fill", "sparkles"], keeperIndex: 1) : previewTiles,
            videoGroups: result.groups,
            videoSummary: result.summary
        )
    }

    private static func fetchAllVideoAssets() -> [PHAsset] {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.includeHiddenAssets = false
        options.includeAssetSourceTypes = [.typeUserLibrary, .typeCloudShared, .typeiTunesSynced]

        let result = PHAsset.fetchAssets(with: .video, options: options)
        var assets: [PHAsset] = []
        assets.reserveCapacity(result.count)
        result.enumerateObjects { asset, _, _ in
            assets.append(asset)
        }
        return assets
    }

    private static func makeGroupedRecommendations(from infos: [VideoAssetInfo]) -> [VideoCleanupGroup] {
        let allInfos = uniqueVideos(from: infos).sorted { lhs, rhs in
            if lhs.creationTime == rhs.creationTime { return lhs.localIdentifier < rhs.localIdentifier }
            return lhs.creationTime > rhs.creationTime
        }
        guard !allInfos.isEmpty else { return [] }

        let largestVideos = Array(allInfos.sorted { $0.estimatedSizeMB > $1.estimatedSizeMB }.prefix(120))
        let longestVideos = Array(allInfos.filter { $0.durationSeconds >= 60 }.sorted { $0.durationSeconds > $1.durationSeconds }.prefix(120))
        let screenRecordings = allInfos.filter(\.isScreenRecording).sorted { $0.estimatedSizeMB > $1.estimatedSizeMB }
        let fourKVideos = allInfos.filter(\.is4K).sorted { $0.estimatedSizeMB > $1.estimatedSizeMB }
        let compressibleVideos = allInfos.filter(\.isCompressible).sorted { $0.estimatedSavingsMB > $1.estimatedSavingsMB }
        let recentLargeVideos = allInfos.filter(\.isRecentlyCreated).sorted { $0.creationTime > $1.creationTime }
        let olderLargeVideos = allInfos.filter { !$0.isRecentlyCreated }.sorted { $0.estimatedSizeMB > $1.estimatedSizeMB }

        var groups: [VideoCleanupGroup] = []
        var consumedInPrimarySections = Set<String>()

        appendGroup(
            to: &groups,
            infos: largestVideos,
            id: "all-videos-largest-first",
            title: "All Videos",
            subtitle: "Every accessible video, sorted by storage impact",
            suggestedAction: "Review before cleanup",
            confidence: 0.93,
            consumed: &consumedInPrimarySections
        )
        appendGroup(
            to: &groups,
            infos: longestVideos.filter { !consumedInPrimarySections.contains($0.localIdentifier) },
            id: "longest-videos",
            title: "Longest Videos",
            subtitle: "Long clips that can be reviewed or compressed",
            suggestedAction: "Review & Compress",
            confidence: 0.88,
            consumed: &consumedInPrimarySections
        )
        appendGroup(
            to: &groups,
            infos: screenRecordings.filter { !consumedInPrimarySections.contains($0.localIdentifier) },
            id: "screen-recordings",
            title: "Screen Recordings",
            subtitle: "Recordings often have high cleanup potential",
            suggestedAction: "Remove screen recording",
            confidence: 0.90,
            consumed: &consumedInPrimarySections
        )
        appendGroup(
            to: &groups,
            infos: fourKVideos.filter { !consumedInPrimarySections.contains($0.localIdentifier) },
            id: "4k-videos",
            title: "4K Videos",
            subtitle: "Compress from 4K to 1080p for storage savings",
            suggestedAction: "Compress from 4K to 1080p",
            confidence: 0.92,
            consumed: &consumedInPrimarySections
        )
        appendGroup(
            to: &groups,
            infos: compressibleVideos.filter { !consumedInPrimarySections.contains($0.localIdentifier) },
            id: "compressible-videos",
            title: "Compressible Videos",
            subtitle: "High-bitrate videos with estimated savings",
            suggestedAction: "Compress video",
            confidence: 0.86,
            consumed: &consumedInPrimarySections
        )
        appendGroup(
            to: &groups,
            infos: recentLargeVideos.filter { !consumedInPrimarySections.contains($0.localIdentifier) },
            id: "recent-large-videos",
            title: "Recently Added Large Videos",
            subtitle: "Newer videos taking significant storage",
            suggestedAction: "Review manually",
            confidence: 0.78,
            consumed: &consumedInPrimarySections
        )
        appendGroup(
            to: &groups,
            infos: olderLargeVideos.filter { !consumedInPrimarySections.contains($0.localIdentifier) },
            id: "older-large-videos",
            title: "Older Large Videos",
            subtitle: "Older heavy videos to review for cleanup",
            suggestedAction: "Review & Compress",
            confidence: 0.80,
            consumed: &consumedInPrimarySections
        )

        let remainingInfos = allInfos.filter { !consumedInPrimarySections.contains($0.localIdentifier) }
        appendGroup(
            to: &groups,
            infos: remainingInfos,
            id: "other-videos",
            title: "Other Videos",
            subtitle: "Smaller clips included for full review",
            suggestedAction: "Keep or Review",
            confidence: 0.72,
            consumed: &consumedInPrimarySections
        )

        return groups
    }

    private static func appendGroup(
        to groups: inout [VideoCleanupGroup],
        infos: [VideoAssetInfo],
        id: String,
        title: String,
        subtitle: String,
        suggestedAction: String,
        confidence: Double,
        consumed: inout Set<String>
    ) {
        let uniqueInfos = uniqueVideos(from: infos)
        guard !uniqueInfos.isEmpty else { return }
        let videos = uniqueInfos.map { makeVideoItem(from: $0, suggestedAction: suggestedAction) }
        guard !videos.isEmpty else { return }
        groups.append(
            VideoCleanupGroup(
                id: id,
                title: title,
                subtitle: subtitle,
                videos: videos,
                suggestedAction: suggestedAction,
                confidence: confidence
            )
        )
        consumed.formUnion(videos.map(\.assetIdentifier))
    }

    private static func makeVideoItem(from info: VideoAssetInfo, suggestedAction: String) -> VideoCleanupItem {
        let action = actionLabel(for: info, fallback: suggestedAction)
        let isSelected = !info.isFavorite && info.estimatedSavingsMB >= 30 && action != "Already Optimized"
        let compressedSize = max(1, info.estimatedCompressedSizeMB(for: .balanced))

        return VideoCleanupItem(
            id: info.localIdentifier,
            assetIdentifier: info.localIdentifier,
            displayTitle: info.displayTitle,
            durationText: formatDuration(info.durationSeconds),
            durationSeconds: info.durationSeconds,
            originalSizeMB: info.estimatedSizeMB,
            balancedCompressedSizeMB: compressedSize,
            resolutionLabel: info.resolutionLabel,
            frameRateLabel: info.frameRateLabel,
            createdAtText: info.createdAtText,
            recordedDateText: info.recordedDateText,
            recordedTimeText: info.recordedTimeText,
            locationText: info.locationText,
            locationShortText: info.locationShortText,
            locationSortKey: info.locationSortKey,
            rawCoordinatesText: info.rawCoordinatesText,
            locationLatitude: info.locationLatitude,
            locationLongitude: info.locationLongitude,
            fileTypeLabel: info.fileTypeLabel,
            isSelectedByDefault: isSelected,
            isFavorite: info.isFavorite,
            isProtected: info.isFavorite,
            isRecommendedDeletion: false,
            badges: badges(for: info, action: action),
            cleanupAction: action,
            creationTime: info.creationTime,
            hasLocation: info.hasLocation
        )
    }

    private static func makeSummary(from infos: [VideoAssetInfo], groups: [VideoCleanupGroup]) -> VideoScanSummary {
        let groupedVideoIDs = Set(groups.flatMap { group in group.videos.map(\.assetIdentifier) })
        let uniqueVideos = uniqueVideos(from: infos).filter { groupedVideoIDs.contains($0.localIdentifier) }
        let selectedVideos = uniqueVideos.filter { !$0.isFavorite && $0.estimatedSavingsMB >= 30 && actionLabel(for: $0, fallback: "Compress video") != "Already Optimized" }
        let originalStorage = selectedVideos.reduce(0) { $0 + $1.estimatedSizeMB }
        let afterCompression = selectedVideos.reduce(0) { $0 + $1.estimatedCompressedSizeMB(for: .balanced) }
        let savings = max(0, originalStorage - afterCompression)
        let reduction = originalStorage > 0 ? Double(savings) / Double(originalStorage) : 0

        return VideoScanSummary(
            videosScanned: infos.count,
            largeVideosFound: uniqueVideos.filter(\.isCleanupWorthy).count,
            selectedForCompressionCount: selectedVideos.count,
            selectedForDeletionCount: 0,
            originalStorageMB: originalStorage,
            estimatedStorageAfterCompressionMB: afterCompression,
            estimatedSavingsMB: savings,
            estimatedReductionPercent: reduction
        )
    }

    private static func uniqueVideos(from infos: [VideoAssetInfo]) -> [VideoAssetInfo] {
        var seen = Set<String>()
        var output: [VideoAssetInfo] = []
        output.reserveCapacity(infos.count)
        for info in infos where !seen.contains(info.localIdentifier) {
            seen.insert(info.localIdentifier)
            output.append(info)
        }
        return output
    }

    private static func actionLabel(for info: VideoAssetInfo, fallback: String) -> String {
        if info.isFavorite { return "Favorite — Keep" }
        if info.estimatedSavingsMB < 18 && !info.isScreenRecording { return "Already Optimized" }
        if info.isScreenRecording { return "Remove screen recording" }
        if info.is4K { return "Compress from 4K to 1080p" }
        if info.estimatedSizeMB >= 500 { return "Large File" }
        if info.durationSeconds >= 600 { return "Compress Recommended" }
        return fallback
    }

    private static func badges(for info: VideoAssetInfo, action: String) -> [String] {
        var output: [String] = []
        if info.isFavorite { output.append("Favorite — Keep") }
        if info.isScreenRecording { output.append("Screen Recording") }
        if info.is4K { output.append("4K Video") }
        if info.isSlowMotion { output.append("Slow Motion") }
        if info.isCinematic { output.append("Cinematic") }
        if info.isEdited { output.append("Edited") }
        if info.estimatedSizeMB >= 500 { output.append("Large File") }
        if info.durationSeconds >= 300 { output.append("Long Video") }
        if output.isEmpty { output.append(action) }
        return Array(output.prefix(4))
    }

    private static func formatDuration(_ seconds: Double) -> String {
        let totalSeconds = max(0, Int(seconds.rounded()))
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60
        if hours > 0 { return String(format: "%d:%02d:%02d", hours, minutes, seconds) }
        return String(format: "%d:%02d", minutes, seconds)
    }

    private static func isVideoAssetDisplayable(_ asset: PHAsset) -> Bool {
        requestVideoThumbnail(for: asset, targetSize: CGSize(width: 48, height: 48), networkAccessAllowed: false) != nil
            || requestVideoThumbnail(for: asset, targetSize: CGSize(width: 48, height: 48), networkAccessAllowed: true) != nil
            || requestVideoThumbnail(for: asset, targetSize: CGSize(width: 24, height: 24), networkAccessAllowed: true) != nil
    }

    private static func requestVideoThumbnail(for asset: PHAsset, targetSize: CGSize, networkAccessAllowed: Bool) -> UIImage? {
        let options = PHImageRequestOptions()
        options.deliveryMode = .fastFormat
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = networkAccessAllowed
        options.isSynchronous = true

        var thumbnail: UIImage?
        PHImageManager.default().requestImage(
            for: asset,
            targetSize: targetSize,
            contentMode: .aspectFill,
            options: options
        ) { image, _ in
            thumbnail = image
        }
        return thumbnail
    }
}

nonisolated struct VideoScanResult: Sendable {
    let summary: VideoScanSummary
    let groups: [VideoCleanupGroup]
    let skippedUnavailableCount: Int

    init(summary: VideoScanSummary, groups: [VideoCleanupGroup], skippedUnavailableCount: Int = 0) {
        self.summary = summary
        self.groups = groups
        self.skippedUnavailableCount = skippedUnavailableCount
    }
}

nonisolated struct VideoScanProgress: Sendable {
    let stage: VideoScanStage
    let scannedCount: Int
    let totalCount: Int
    let progress: Double
}

nonisolated enum VideoScanStage: String, Sendable {
    case readingLibrary = "Reading video library"
    case findingLargeVideos = "Reading video metadata"
    case checkingDuration = "Checking video duration"
    case estimatingCompression = "Preparing video previews"
    case preparingRecommendations = "Preparing recommendations"
}

nonisolated enum VideoCompressionLevel: String, CaseIterable, Sendable {
    case low = "Low Compression / Best Quality"
    case balanced = "Balanced / Recommended"
    case high = "High Compression / Maximum Savings"

    var ratio: Double {
        switch self {
        case .low:
            0.78
        case .balanced:
            0.58
        case .high:
            0.42
        }
    }
}

nonisolated private struct VideoAssetInfo: Hashable, Sendable {
    let localIdentifier: String
    let creationTime: TimeInterval
    let modificationTime: TimeInterval
    let pixelWidth: Int
    let pixelHeight: Int
    let durationSeconds: Double
    let isFavorite: Bool
    let mediaSubtypesRawValue: UInt
    let sourceIndex: Int
    let resourceSizeMB: Int?
    let locationLatitude: Double?
    let locationLongitude: Double?
    let fileTypeLabel: String

    init(asset: PHAsset, sourceIndex: Int) {
        let creationDate = asset.creationDate ?? .distantPast
        let modificationDate = asset.modificationDate ?? creationDate
        self.localIdentifier = asset.localIdentifier
        self.creationTime = creationDate.timeIntervalSince1970
        self.modificationTime = modificationDate.timeIntervalSince1970
        self.pixelWidth = asset.pixelWidth
        self.pixelHeight = asset.pixelHeight
        self.durationSeconds = asset.duration
        self.isFavorite = asset.isFavorite
        self.mediaSubtypesRawValue = asset.mediaSubtypes.rawValue
        self.sourceIndex = sourceIndex
        self.resourceSizeMB = Self.resourceSizeMB(for: asset)
        self.locationLatitude = asset.location?.coordinate.latitude
        self.locationLongitude = asset.location?.coordinate.longitude
        self.fileTypeLabel = Self.fileTypeLabel(for: asset)
    }

    var estimatedSizeMB: Int {
        if let resourceSizeMB, resourceSizeMB > 0 { return resourceSizeMB }
        let megapixels = Double(max(1, pixelWidth * pixelHeight)) / 1_000_000
        let minutes = max(0.12, durationSeconds / 60.0)
        let qualityMultiplier = is4K ? 118.0 : (max(pixelWidth, pixelHeight) >= 1920 ? 54.0 : 28.0)
        let subtypeMultiplier = isSlowMotion ? 1.32 : 1.0
        return max(1, Int((minutes * qualityMultiplier * max(0.72, megapixels / 2.1) * subtypeMultiplier).rounded()))
    }

    var estimatedSavingsMB: Int {
        max(0, estimatedSizeMB - estimatedCompressedSizeMB(for: .balanced))
    }

    func estimatedCompressedSizeMB(for level: VideoCompressionLevel) -> Int {
        let baseRatio = level.ratio
        let resolutionAdjustment = is4K ? 0.82 : 1.0
        let optimizedAdjustment = isAlreadyOptimized ? 1.12 : 1.0
        return max(1, Int((Double(estimatedSizeMB) * baseRatio * resolutionAdjustment * optimizedAdjustment).rounded()))
    }

    var isCleanupWorthy: Bool {
        estimatedSizeMB >= 100 || durationSeconds >= 60 || is4K || isScreenRecording || isCompressible
    }

    var isCompressible: Bool {
        estimatedSavingsMB >= 30 && !isAlreadyOptimized
    }

    var isAlreadyOptimized: Bool {
        estimatedSizeMB < 85 && durationSeconds < 180 && !is4K
    }

    var is4K: Bool {
        max(pixelWidth, pixelHeight) >= 3840 || min(pixelWidth, pixelHeight) >= 2160
    }

    var isScreenRecording: Bool {
        mediaSubtypes.contains(.videoScreenRecording)
    }

    var isSlowMotion: Bool {
        mediaSubtypes.contains(.videoHighFrameRate)
    }

    var isCinematic: Bool {
        if #available(iOS 15.0, *) {
            return mediaSubtypes.contains(.videoCinematic)
        }
        return false
    }

    var isEdited: Bool {
        modificationTime - creationTime > 90
    }

    var isRecentlyCreated: Bool {
        let ninetyDays: TimeInterval = 90 * 24 * 60 * 60
        return Date().timeIntervalSince1970 - creationTime <= ninetyDays
    }

    var displayTitle: String {
        if isScreenRecording { return "Screen Recording" }
        if is4K { return "4K Video" }
        if isSlowMotion { return "Slow-Mo Video" }
        if isCinematic { return "Cinematic Video" }
        return "Video"
    }

    var resolutionLabel: String {
        if is4K { return "4K" }
        if max(pixelWidth, pixelHeight) >= 1920 { return "1080p" }
        if max(pixelWidth, pixelHeight) >= 1280 { return "720p" }
        return "\(pixelWidth)×\(pixelHeight)"
    }

    var frameRateLabel: String {
        isSlowMotion ? "120+ fps" : "30 fps"
    }

    var createdAtText: String {
        guard creationTime > Date.distantPast.timeIntervalSince1970 + 1 else { return "Date recorded: Not available" }
        let date = Date(timeIntervalSince1970: creationTime)
        return date.formatted(.dateTime.month(.abbreviated).day().year())
    }

    var recordedDateText: String {
        guard creationTime > Date.distantPast.timeIntervalSince1970 + 1 else { return "Date recorded: Not available" }
        let date = Date(timeIntervalSince1970: creationTime)
        return date.formatted(.dateTime.month(.abbreviated).day().year())
    }

    var recordedTimeText: String {
        guard creationTime > Date.distantPast.timeIntervalSince1970 + 1 else { return "Time recorded: Not available" }
        let date = Date(timeIntervalSince1970: creationTime)
        return date.formatted(.dateTime.hour().minute())
    }

    var locationText: String {
        hasLocation ? "Loading…" : "Not available"
    }

    var locationShortText: String {
        hasLocation ? "Loading…" : "Not available"
    }

    var locationSortKey: String {
        hasLocation ? "Location Loading" : "~Location Not Available"
    }

    var rawCoordinatesText: String? {
        guard let locationLatitude, let locationLongitude else { return nil }
        return String(format: "%.4f, %.4f", locationLatitude, locationLongitude)
    }

    var hasLocation: Bool {
        locationLatitude != nil && locationLongitude != nil
    }

    private var mediaSubtypes: PHAssetMediaSubtype {
        PHAssetMediaSubtype(rawValue: mediaSubtypesRawValue)
    }

    private static func fileTypeLabel(for asset: PHAsset) -> String {
        let resources = PHAssetResource.assetResources(for: asset)
        guard let resource = resources.first(where: { $0.type == .video || $0.type == .fullSizeVideo }) ?? resources.first else { return "Not available" }
        let filenameExtension = (resource.originalFilename as NSString).pathExtension.uppercased()
        if !filenameExtension.isEmpty { return filenameExtension }
        if resource.uniformTypeIdentifier.localizedCaseInsensitiveContains("quicktime") { return "MOV" }
        if resource.uniformTypeIdentifier.localizedCaseInsensitiveContains("mpeg-4") { return "MP4" }
        return resource.uniformTypeIdentifier.isEmpty ? "Not available" : resource.uniformTypeIdentifier
    }

    private static func resourceSizeMB(for asset: PHAsset) -> Int? {
        let resources = PHAssetResource.assetResources(for: asset)
        let videoResources = resources.filter { resource in
            switch resource.type {
            case .video, .fullSizeVideo, .adjustmentBaseVideo:
                true
            default:
                false
            }
        }
        let byteCount = videoResources.compactMap { resourceSizeBytes(for: $0) }.max() ?? resources.compactMap { resourceSizeBytes(for: $0) }.max()
        guard let byteCount, byteCount > 0 else { return nil }
        return max(1, Int((Double(byteCount) / 1_048_576.0).rounded(.up)))
    }

    private static func resourceSizeBytes(for resource: PHAssetResource) -> Int64? {
        if let value = resource.value(forKey: "fileSize") as? Int64 { return value }
        if let value = resource.value(forKey: "fileSize") as? Int { return Int64(value) }
        if let value = resource.value(forKey: "fileSize") as? CLong { return Int64(value) }
        if let value = resource.value(forKey: "fileSize") as? NSNumber { return value.int64Value }
        return nil
    }
}
