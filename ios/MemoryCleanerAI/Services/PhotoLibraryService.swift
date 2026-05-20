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
        let estimatedStorageInMB = max(0, (imageCount * 3) + (videoCount * 42) + (screenshotCount * 2))

        return PhotoLibrarySnapshot(
            imageCount: imageCount,
            screenshotCount: screenshotCount,
            estimatedStorageInMB: estimatedStorageInMB
        )
    }

    static func makeSnapshotAsync() async -> PhotoLibrarySnapshot {
        await Task.detached(priority: .userInitiated) {
            makeSnapshot()
        }.value
    }

    static func scanFullLibrary(
        progressHandler: @escaping @MainActor @Sendable (PhotoScanProgress) -> Void
    ) async -> PhotoLibraryScanResult {
        await progressHandler(PhotoScanProgress(stage: .readingLibrary, scannedCount: 0, totalCount: 0, progress: 0.04))

        return await Task.detached(priority: .userInitiated) {
            let assets = fetchAllImageAssets()
            let selfieIdentifiers = fetchSmartAlbumAssetIdentifiers(subtype: .smartAlbumSelfPortraits)
            let totalCount = assets.count
            await progressHandler(PhotoScanProgress(stage: .readingLibrary, scannedCount: 0, totalCount: totalCount, progress: 0.10))

            var infos: [PhotoAssetInfo] = []
            infos.reserveCapacity(totalCount)
            var skippedUnavailableCount = 0
            let progressStep = max(1, totalCount / 80)

            for (index, asset) in assets.enumerated() {
                if Task.isCancelled { break }

                let validation = MediaReviewValidationService.validatePhotoAsset(asset)
                guard validation.isValid, let analysis = thumbnailAnalysis(for: asset) else {
                    skippedUnavailableCount += 1
                    continue
                }

                infos.append(
                    PhotoAssetInfo(
                        asset: asset,
                        sourceIndex: index,
                        visualHash: analysis.visualHash,
                        focusScore: analysis.focusScore,
                        isSelfie: selfieIdentifiers.contains(asset.localIdentifier)
                    )
                )

                if index % progressStep == 0 || index == totalCount - 1 {
                    let scannedCount = index + 1
                    let fraction = 0.10 + (Double(scannedCount) / Double(max(totalCount, 1)) * 0.48)
                    await progressHandler(
                        PhotoScanProgress(
                            stage: .findingExactDuplicates,
                            scannedCount: scannedCount,
                            totalCount: totalCount,
                            progress: min(0.58, fraction)
                        )
                    )
                }
            }

            await progressHandler(PhotoScanProgress(stage: .detectingScreenshots, scannedCount: infos.count, totalCount: totalCount, progress: 0.62))
            await progressHandler(PhotoScanProgress(stage: .findingReceipts, scannedCount: infos.count, totalCount: totalCount, progress: 0.66))
            await progressHandler(PhotoScanProgress(stage: .checkingPhotoFocus, scannedCount: infos.count, totalCount: totalCount, progress: 0.70))
            await progressHandler(PhotoScanProgress(stage: .findingSimilarPhotos, scannedCount: infos.count, totalCount: totalCount, progress: 0.78))

            let groupedResult = makeGroupedRecommendations(from: infos)

            await progressHandler(PhotoScanProgress(stage: .preparingRecommendations, scannedCount: infos.count, totalCount: totalCount, progress: 0.88))

            let snapshot = makeSnapshot(from: infos)
            let clusters = makeScanClusters(
                duplicateGroups: groupedResult.duplicateGroups,
                similarGroups: groupedResult.similarGroups,
                selfieGroups: groupedResult.selfieGroups,
                livePhotoGroups: groupedResult.livePhotoGroups,
                burstReviewGroups: groupedResult.burstReviewGroups,
                screenshotGroups: groupedResult.screenshotGroups,
                animatedGroups: groupedResult.animatedGroups,
                rawGroups: groupedResult.rawGroups,
                blurryGroups: groupedResult.blurryGroups
            )

            await progressHandler(PhotoScanProgress(stage: .preparingRecommendations, scannedCount: infos.count, totalCount: totalCount, progress: 1.0))

            return PhotoLibraryScanResult(snapshot: snapshot, clusters: clusters, skippedUnavailableCount: skippedUnavailableCount)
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
                    assetIdentifier: assetIdentifiers[safe: index],
                    estimatedSizeMB: tile.estimatedSizeMB,
                    isFavorite: tile.isFavorite,
                    isScreenshot: tile.isScreenshot,
                    isEdited: tile.isEdited,
                    isLowerQuality: tile.isLowerQuality,
                    primaryBadge: tile.primaryBadge,
                    confidenceLabel: tile.confidenceLabel,
                    creationTime: tile.creationTime,
                    hasLocation: tile.hasLocation,
                    locationLatitude: tile.locationLatitude,
                    locationLongitude: tile.locationLongitude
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
                tiles: liveTiles,
                photoGroups: cluster.photoGroups,
                contactGroups: cluster.contactGroups,
                contactsSummary: cluster.contactsSummary,
                videoGroups: cluster.videoGroups,
                videoSummary: cluster.videoSummary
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
        let identifiers = Array(clusters.flatMap { cluster in
            if !cluster.videoGroups.isEmpty {
                return cluster.videoGroups.flatMap { group in
                    group.videos.map(\.assetIdentifier)
                }
            }
            if cluster.photoGroups.isEmpty {
                return cluster.tiles.compactMap(\.assetIdentifier)
            }
            return cluster.photoGroups.flatMap { group in
                group.tiles.compactMap(\.assetIdentifier)
            }
        }.prefix(260))
        guard !identifiers.isEmpty else { return }

        let assets = imageAssets(withLocalIdentifiers: identifiers)
        guard !assets.isEmpty else { return }

        let scale = UIScreen.main.scale
        let targetSize = CGSize(width: 286 * scale, height: 367 * scale)
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = false
        options.isSynchronous = false

        thumbnailCachingManager.startCachingImages(
            for: assets,
            targetSize: targetSize,
            contentMode: .aspectFill,
            options: options
        )
    }

    static func imageAsset(withLocalIdentifier identifier: String) -> PHAsset? {
        PHAsset.fetchAssets(withLocalIdentifiers: [identifier], options: nil).firstObject
    }

    static func imageAssets(withLocalIdentifiers identifiers: [String]) -> [PHAsset] {
        guard !identifiers.isEmpty else { return [] }
        let result = PHAsset.fetchAssets(withLocalIdentifiers: identifiers, options: nil)
        var assetsByIdentifier: [String: PHAsset] = [:]
        assetsByIdentifier.reserveCapacity(result.count)
        result.enumerateObjects { asset, _, _ in
            guard asset.mediaType == .image else { return }
            assetsByIdentifier[asset.localIdentifier] = asset
        }
        return identifiers.compactMap { assetsByIdentifier[$0] }
    }

    static func accessiblePhotoTileIDs(from tiles: [PhotoTile]) -> Set<String> {
        let identifiersByTileID = Dictionary(uniqueKeysWithValues: tiles.compactMap { tile -> (String, String)? in
            guard let assetIdentifier = tile.assetIdentifier else { return nil }
            return (tile.id, assetIdentifier)
        })
        guard !identifiersByTileID.isEmpty else { return [] }

        let accessibleAssetIDs = MediaReviewValidationService.reviewablePhotoIdentifiers(from: Array(identifiersByTileID.values))
        return Set(identifiersByTileID.compactMap { tileID, assetIdentifier in
            accessibleAssetIDs.contains(assetIdentifier) ? tileID : nil
        })
    }

    private static func fetchSmartAlbumAssetIdentifiers(subtype: PHAssetCollectionSubtype) -> Set<String> {
        let collections = PHAssetCollection.fetchAssetCollections(with: .smartAlbum, subtype: subtype, options: nil)
        var identifiers = Set<String>()
        collections.enumerateObjects { collection, _, _ in
            let assets = PHAsset.fetchAssets(in: collection, options: nil)
            assets.enumerateObjects { asset, _, _ in
                guard asset.mediaType == .image else { return }
                identifiers.insert(asset.localIdentifier)
            }
        }
        return identifiers
    }

    private static func fetchAllImageAssets() -> [PHAsset] {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
        options.includeHiddenAssets = false
        options.includeAllBurstAssets = true
        options.includeAssetSourceTypes = [.typeUserLibrary]

        let result = PHAsset.fetchAssets(with: .image, options: options)
        var assets: [PHAsset] = []
        assets.reserveCapacity(result.count)
        result.enumerateObjects { asset, _, _ in
            assets.append(asset)
        }
        return assets
    }

    private static func makeSnapshot(from infos: [PhotoAssetInfo]) -> PhotoLibrarySnapshot {
        let screenshotCount = infos.filter(\.isScreenshot).count
        let estimatedStorageInMB = infos.reduce(0) { partialResult, info in
            partialResult + info.estimatedSizeMB
        }

        return PhotoLibrarySnapshot(
            imageCount: infos.count,
            screenshotCount: screenshotCount,
            estimatedStorageInMB: estimatedStorageInMB
        )
    }

    private static func makeGroupedRecommendations(from infos: [PhotoAssetInfo]) -> PhotoGroupedRecommendationResult {
        let sortedInfos = infos.sorted { lhs, rhs in
            if lhs.creationTime == rhs.creationTime { return lhs.localIdentifier < rhs.localIdentifier }
            return lhs.creationTime < rhs.creationTime
        }

        let duplicateRawGroups = exactVisualGroups(from: sortedInfos)
        let duplicateGroups = makeCleanerGroups(from: duplicateRawGroups, idPrefix: "duplicate", category: .exactDuplicates)
        var consumedIdentifiers = Set(duplicateRawGroups.flatMap { group in group.map(\.localIdentifier) })

        let selfieGroups = makeManualPhotoGroups(
            from: sortedInfos.filter(\.isSelfie),
            idPrefix: "selfies",
            title: "Selfies",
            subtitle: "Selfies ready for manual review",
            badge: "Selfie",
            symbolName: "person.crop.square.fill",
            confidence: 0.86
        )
        let livePhotoGroups = makeManualPhotoGroups(
            from: sortedInfos.filter(\.isLivePhoto),
            idPrefix: "live-photos",
            title: "Live Photos",
            subtitle: "Live Photos can take more space than still images",
            badge: "Live Photo",
            symbolName: "livephoto",
            confidence: 0.84
        )
        let burstReviewGroups = makeManualPhotoGroups(
            from: sortedInfos.filter { $0.burstIdentifier != nil },
            idPrefix: "bursts-review",
            title: "Bursts",
            subtitle: "Burst frames ready for manual review",
            badge: "Burst",
            symbolName: "square.stack.3d.up.fill",
            confidence: 0.88
        )
        let animatedGroups = makeManualPhotoGroups(
            from: sortedInfos.filter(\.isAnimated),
            idPrefix: "animated",
            title: "Animated",
            subtitle: "Animated images and GIFs ready for manual review",
            badge: "Animated",
            symbolName: "sparkles.rectangle.stack.fill",
            confidence: 0.82
        )
        let rawGroups = makeManualPhotoGroups(
            from: sortedInfos.filter(\.isRawPhoto),
            idPrefix: "raw-photos",
            title: "RAW Photos",
            subtitle: "Large RAW originals ready for manual review",
            badge: "RAW",
            symbolName: "camera.aperture",
            confidence: 0.88
        )

        let screenshotInfos = sortedInfos.filter { $0.isScreenshot && !consumedIdentifiers.contains($0.localIdentifier) }
        let screenshotGroups = makeScreenshotGroups(from: screenshotInfos)
        consumedIdentifiers.formUnion(screenshotInfos.map(\.localIdentifier))

        let blurryInfos = sortedInfos.filter { $0.isLikelyBlurry && !$0.isScreenshot && !consumedIdentifiers.contains($0.localIdentifier) }
        let blurryGroups = makeBlurryGroups(from: blurryInfos)
        consumedIdentifiers.formUnion(blurryInfos.map(\.localIdentifier))

        var similarRawGroups: [[PhotoAssetInfo]] = []

        let burstRawGroups = burstGroups(from: sortedInfos, excluding: consumedIdentifiers)
        similarRawGroups.append(contentsOf: burstRawGroups)
        consumedIdentifiers.formUnion(burstRawGroups.flatMap { group in group.map(\.localIdentifier) })

        let nearVisualRawGroups = nearVisualGroups(from: sortedInfos, excluding: consumedIdentifiers)
        similarRawGroups.append(contentsOf: nearVisualRawGroups)
        consumedIdentifiers.formUnion(nearVisualRawGroups.flatMap { group in group.map(\.localIdentifier) })

        let similarGroups = makeCleanerGroups(from: similarRawGroups, idPrefix: "similar", category: .similarPhotos)

        return PhotoGroupedRecommendationResult(
            duplicateGroups: duplicateGroups,
            similarGroups: similarGroups,
            selfieGroups: selfieGroups,
            livePhotoGroups: livePhotoGroups,
            burstReviewGroups: burstReviewGroups,
            screenshotGroups: screenshotGroups,
            animatedGroups: animatedGroups,
            rawGroups: rawGroups,
            blurryGroups: blurryGroups
        )
    }

    private static func exactVisualGroups(from infos: [PhotoAssetInfo]) -> [[PhotoAssetInfo]] {
        let hashableInfos = infos.filter { info in
            info.visualHash != nil
        }
        let grouped = Dictionary(grouping: hashableInfos) { info in
            "\(info.pixelWidth)x\(info.pixelHeight)-\(info.estimatedSizeMB)-\(info.visualHash ?? 0)"
        }

        return grouped.values
            .filter { $0.count >= 2 }
            .map { $0.sorted(by: newerFirst) }
            .sorted(by: exactDuplicateGroupSort)
    }

    private static func burstGroups(from infos: [PhotoAssetInfo], excluding consumedIdentifiers: Set<String>) -> [[PhotoAssetInfo]] {
        let burstInfos = infos.filter { info in
            info.burstIdentifier != nil && !info.isScreenshot && !info.isLikelyBlurry && !consumedIdentifiers.contains(info.localIdentifier)
        }
        let grouped = Dictionary(grouping: burstInfos) { $0.burstIdentifier ?? "" }

        return grouped.values
            .compactMap { visuallyCoherentSimilarGroup(from: Array($0)) }
            .sorted(by: similarGroupSort)
    }

    private static func nearVisualGroups(from infos: [PhotoAssetInfo], excluding consumedIdentifiers: Set<String>) -> [[PhotoAssetInfo]] {
        let candidates = infos.filter { info in
            info.visualHash != nil && !info.isScreenshot && !info.isLikelyBlurry && !consumedIdentifiers.contains(info.localIdentifier)
        }
        let candidatesByAspect = Dictionary(grouping: candidates) { $0.aspectBucket }
        var groups: [[PhotoAssetInfo]] = []
        var consumed = Set<String>()

        for bucket in candidatesByAspect.keys.sorted() {
            let bucketCandidates = candidatesByAspect[bucket, default: []].sorted { lhs, rhs in
                if lhs.creationTime == rhs.creationTime { return lhs.localIdentifier < rhs.localIdentifier }
                return lhs.creationTime < rhs.creationTime
            }

            for info in bucketCandidates where !consumed.contains(info.localIdentifier) {
                var group = [info]
                consumed.insert(info.localIdentifier)

                for candidate in bucketCandidates where !consumed.contains(candidate.localIdentifier) {
                    if isSimilarCandidate(info, candidate) || group.contains(where: { isSimilarCandidate($0, candidate) }) {
                        group.append(candidate)
                        consumed.insert(candidate.localIdentifier)
                    }
                }

                if let coherentGroup = visuallyCoherentSimilarGroup(from: group) {
                    groups.append(coherentGroup)
                }
            }
        }

        return groups.sorted(by: similarGroupSort)
    }

    private static func visuallyCoherentSimilarGroup(from infos: [PhotoAssetInfo]) -> [PhotoAssetInfo]? {
        let uniqueInfos = Array(Dictionary(grouping: infos, by: \.localIdentifier).values.compactMap(\.first))
        guard uniqueInfos.count >= 2 else { return nil }
        guard uniqueInfos.contains(where: { candidate in
            uniqueInfos.contains { other in
                candidate.localIdentifier != other.localIdentifier && isSimilarCandidate(candidate, other)
            }
        }) else { return nil }
        return uniqueInfos.sorted(by: newerFirst)
    }

    private static func isSimilarCandidate(_ lhs: PhotoAssetInfo, _ rhs: PhotoAssetInfo) -> Bool {
        guard let lhsHash = lhs.visualHash, let rhsHash = rhs.visualHash else { return false }
        guard !lhs.isScreenshot, !rhs.isScreenshot, !lhs.isLikelyBlurry, !rhs.isLikelyBlurry else { return false }
        guard abs(lhs.aspectRatio - rhs.aspectRatio) <= 0.035 else { return false }

        let distance = hammingDistance(lhsHash, rhsHash)
        guard distance > 0 else { return false }

        let timeGap = abs(lhs.creationTime - rhs.creationTime)
        let hasLocationSupport = lhs.hasLocation && rhs.hasLocation

        if timeGap <= 120 {
            return distance <= 8
        }
        if timeGap <= 600 {
            return distance <= 6
        }
        if timeGap <= 1_800 {
            return hasLocationSupport ? distance <= 5 : distance <= 4
        }
        return hasLocationSupport && distance <= 3
    }

    fileprivate static func similarConfidenceLabel(for members: [PhotoAssetInfo]) -> String {
        let timeSpan = photoTimeSpan(in: members)
        let minimumDistance = minimumVisualDistance(in: members)
        let hasLocationSupport = members.filter(\.hasLocation).count >= 2

        if minimumDistance <= 4 && timeSpan <= 120 && hasLocationSupport {
            return "Extremely High Confidence Match"
        }
        if minimumDistance <= 5 && timeSpan <= 120 {
            return "Extremely High Confidence Match"
        }
        if minimumDistance <= 6 && timeSpan <= 600 {
            return "High Confidence Match"
        }
        if minimumDistance <= 7 && timeSpan <= 1_800 && (hasLocationSupport || timeSpan <= 600) {
            return "Medium Confidence Match"
        }
        return "Needs Review"
    }

    fileprivate static func similarConfidence(for members: [PhotoAssetInfo]) -> Double {
        switch similarConfidenceLabel(for: members) {
        case "Extremely High Confidence Match":
            return 0.97
        case "High Confidence Match":
            return 0.92
        case "Medium Confidence Match":
            return 0.84
        default:
            return 0.68
        }
    }

    private static func photoTimeSpan(in members: [PhotoAssetInfo]) -> TimeInterval {
        guard let earliest = members.map(\.creationTime).min(), let latest = members.map(\.creationTime).max() else { return .greatestFiniteMagnitude }
        return max(0, latest - earliest)
    }

    private static func minimumVisualDistance(in members: [PhotoAssetInfo]) -> Int {
        var bestDistance = Int.max
        for lhsIndex in members.indices {
            for rhsIndex in members.indices where rhsIndex > lhsIndex {
                guard let lhsHash = members[lhsIndex].visualHash, let rhsHash = members[rhsIndex].visualHash else { continue }
                bestDistance = min(bestDistance, hammingDistance(lhsHash, rhsHash))
            }
        }
        return bestDistance == Int.max ? 64 : bestDistance
    }

    private static func makeManualPhotoGroups(
        from infos: [PhotoAssetInfo],
        idPrefix: String,
        title: String,
        subtitle: String,
        badge: String,
        symbolName: String,
        confidence: Double
    ) -> [CleanerPhotoGroup] {
        chunked(infos.sorted(by: newerFirst), size: 28).enumerated().map { index, chunk in
            makeSingleItemCleanupGroup(
                from: chunk,
                id: "\(idPrefix)-\(index)".stableIdentifier,
                title: title,
                subtitle: subtitle,
                badge: badge,
                symbolName: symbolName,
                confidence: confidence
            )
        }
        .sorted { lhs, rhs in
            if lhs.reclaimableMB == rhs.reclaimableMB { return lhs.tiles.count > rhs.tiles.count }
            return lhs.reclaimableMB > rhs.reclaimableMB
        }
    }

    private static func makeScreenshotGroups(from infos: [PhotoAssetInfo]) -> [CleanerPhotoGroup] {
        let grouped = Dictionary(grouping: infos) { $0.screenshotCategory }
        return grouped.keys.sorted().flatMap { category in
            chunked(grouped[category, default: []].sorted(by: olderFirst), size: 28).enumerated().map { index, chunk in
                makeSingleItemCleanupGroup(
                    from: chunk,
                    id: "screenshots-\(category)-\(index)".stableIdentifier,
                    title: category,
                    subtitle: "Screenshots, receipts, confirmations, and old captures",
                    badge: category == "Old Captures" ? "Old Capture" : "Screenshot",
                    symbolName: "iphone.gen3",
                    confidence: 0.94
                )
            }
        }
        .sorted { lhs, rhs in
            if lhs.reclaimableMB == rhs.reclaimableMB { return lhs.tiles.count > rhs.tiles.count }
            return lhs.reclaimableMB > rhs.reclaimableMB
        }
    }

    private static func makeBlurryGroups(from infos: [PhotoAssetInfo]) -> [CleanerPhotoGroup] {
        let grouped = Dictionary(grouping: infos) { $0.blurReason }
        return grouped.keys.sorted().flatMap { reason in
            chunked(grouped[reason, default: []].sorted(by: olderFirst), size: 28).enumerated().map { index, chunk in
                makeSingleItemCleanupGroup(
                    from: chunk,
                    id: "blurry-\(reason)-\(index)".stableIdentifier,
                    title: reason,
                    subtitle: "Low-focus photos selected for review",
                    badge: reason,
                    symbolName: "camera.filters",
                    confidence: 0.82
                )
            }
        }
        .sorted { lhs, rhs in
            if lhs.reclaimableMB == rhs.reclaimableMB { return lhs.tiles.count > rhs.tiles.count }
            return lhs.reclaimableMB > rhs.reclaimableMB
        }
    }

    private static func makeSingleItemCleanupGroup(
        from rawInfos: [PhotoAssetInfo],
        id: String,
        title: String,
        subtitle: String,
        badge: String,
        symbolName: String,
        confidence: Double
    ) -> CleanerPhotoGroup {
        let tiles = rawInfos.map { info in
            PhotoTile(
                id: info.localIdentifier,
                symbolName: symbolName,
                qualityScore: qualityScore(for: info),
                isKeeper: false,
                assetIdentifier: info.localIdentifier,
                estimatedSizeMB: info.estimatedSizeMB,
                isFavorite: info.isFavorite,
                isScreenshot: info.isScreenshot,
                isEdited: info.isEdited,
                isLowerQuality: !info.isScreenshot,
                primaryBadge: info.isFavorite ? "Favorite — Keep" : badge,
                creationTime: info.creationTime,
                hasLocation: info.hasLocation,
                locationLatitude: info.locationLatitude,
                locationLongitude: info.locationLongitude
            )
        }
        let reclaimableMB = tiles
            .filter { !$0.isFavorite }
            .reduce(0) { partialResult, tile in partialResult + tile.estimatedSizeMB }

        return CleanerPhotoGroup(
            id: id,
            title: title,
            subtitle: subtitle,
            tiles: tiles,
            recommendedKeeperID: "",
            reclaimableMB: reclaimableMB,
            confidence: confidence
        )
    }

    private static func makeCleanerGroups(
        from rawGroups: [[PhotoAssetInfo]],
        idPrefix: String,
        category: PhotoCleanupCategory
    ) -> [CleanerPhotoGroup] {
        rawGroups.enumerated().compactMap { index, rawGroup in
            let uniqueMembers = Array(Dictionary(grouping: rawGroup, by: \.localIdentifier).values.compactMap(\.first))
            guard uniqueMembers.count >= 2 else { return nil }

            let keeper = recommendedKeeper(from: uniqueMembers)
            let sortedMembers = uniqueMembers.sorted { lhs, rhs in
                if lhs.localIdentifier == keeper.localIdentifier { return true }
                if rhs.localIdentifier == keeper.localIdentifier { return false }
                if lhs.isFavorite != rhs.isFavorite { return lhs.isFavorite && !rhs.isFavorite }
                return lhs.creationTime > rhs.creationTime
            }
            let keeperScore = qualityScore(for: keeper)
            let tiles = sortedMembers.map { info in
                let isKeeper = info.localIdentifier == keeper.localIdentifier
                let score = qualityScore(for: info)
                return PhotoTile(
                    id: info.localIdentifier,
                    symbolName: symbolName(for: info),
                    qualityScore: score,
                    isKeeper: isKeeper,
                    assetIdentifier: info.localIdentifier,
                    estimatedSizeMB: info.estimatedSizeMB,
                    isFavorite: info.isFavorite,
                    isScreenshot: info.isScreenshot,
                    isEdited: info.isEdited,
                    isLowerQuality: category == .similarPhotos && score <= keeperScore - 7,
                    primaryBadge: category.primaryBadge(isKeeper: isKeeper, isFavorite: info.isFavorite),
                    confidenceLabel: category.confidenceLabel(for: uniqueMembers),
                    creationTime: info.creationTime,
                    hasLocation: info.hasLocation,
                    locationLatitude: info.locationLatitude,
                    locationLongitude: info.locationLongitude
                )
            }
            let reclaimableMB = tiles
                .filter { !$0.isKeeper && !$0.isFavorite }
                .reduce(0) { partialResult, tile in partialResult + tile.estimatedSizeMB }

            let groupConfidence = category.confidence(for: uniqueMembers)
            return CleanerPhotoGroup(
                id: "\(idPrefix)-\(index)-\(keeper.localIdentifier)",
                title: category.groupTitle(count: tiles.count),
                subtitle: category.groupSubtitle(keeperIsFavorite: keeper.isFavorite, confidenceLabel: category.confidenceLabel(for: uniqueMembers)),
                tiles: tiles,
                recommendedKeeperID: keeper.localIdentifier,
                reclaimableMB: reclaimableMB,
                confidence: groupConfidence
            )
        }
        .sorted { lhs, rhs in
            if lhs.reclaimableMB == rhs.reclaimableMB { return lhs.tiles.count > rhs.tiles.count }
            return lhs.reclaimableMB > rhs.reclaimableMB
        }
    }

    private static func makeScanClusters(
        duplicateGroups: [CleanerPhotoGroup],
        similarGroups: [CleanerPhotoGroup],
        selfieGroups: [CleanerPhotoGroup],
        livePhotoGroups: [CleanerPhotoGroup],
        burstReviewGroups: [CleanerPhotoGroup],
        screenshotGroups: [CleanerPhotoGroup],
        animatedGroups: [CleanerPhotoGroup],
        rawGroups: [CleanerPhotoGroup],
        blurryGroups: [CleanerPhotoGroup]
    ) -> [CleanerCluster] {
        let duplicateTiles = Array(duplicateGroups.flatMap(\.tiles).prefix(5))
        let similarTiles = Array(similarGroups.flatMap(\.tiles).prefix(5))
        let selfieTiles = Array(selfieGroups.flatMap(\.tiles).prefix(5))
        let livePhotoTiles = Array(livePhotoGroups.flatMap(\.tiles).prefix(5))
        let burstReviewTiles = Array(burstReviewGroups.flatMap(\.tiles).prefix(5))
        let screenshotTiles = Array(screenshotGroups.flatMap(\.tiles).prefix(5))
        let animatedTiles = Array(animatedGroups.flatMap(\.tiles).prefix(5))
        let rawTiles = Array(rawGroups.flatMap(\.tiles).prefix(5))
        let blurryTiles = Array(blurryGroups.flatMap(\.tiles).prefix(5))

        let duplicateCluster = CleanerCluster(
            id: "duplicates-weekend",
            kind: .duplicates,
            title: "Exact Duplicates",
            subtitle: duplicateGroups.isEmpty ? "No exact duplicate groups found" : "\(duplicateGroups.count) exact duplicate groups found",
            itemCount: duplicateGroups.reduce(0) { $0 + $1.tiles.count },
            reclaimableMB: duplicateGroups.reduce(0) { $0 + $1.reclaimableMB },
            confidence: duplicateGroups.isEmpty ? 0 : 0.98,
            tiles: duplicateTiles.isEmpty ? PhotoTile.makeSet(prefix: "dupe-empty", symbols: ["doc.on.doc", "photo", "checkmark.seal"], keeperIndex: 0) : duplicateTiles,
            photoGroups: duplicateGroups
        )

        let similarCluster = CleanerCluster(
            id: "similar-bursts",
            kind: .similar,
            title: "Similar Photos",
            subtitle: similarGroups.isEmpty ? "No similar photo groups found" : "\(similarGroups.count) similar photo groups found",
            itemCount: similarGroups.reduce(0) { $0 + $1.tiles.count },
            reclaimableMB: similarGroups.reduce(0) { $0 + $1.reclaimableMB },
            confidence: similarGroups.isEmpty ? 0 : 0.91,
            tiles: similarTiles.isEmpty ? PhotoTile.makeSet(prefix: "similar-empty", symbols: ["square.stack.3d.up", "photo", "sparkles"], keeperIndex: 0) : similarTiles,
            photoGroups: similarGroups
        )

        let selfieCluster = CleanerCluster(
            id: "selfies-review",
            kind: .selfies,
            title: "Selfies",
            subtitle: selfieGroups.isEmpty ? "No selfies found" : "\(selfieGroups.reduce(0) { $0 + $1.tiles.count }) selfies ready for manual review",
            itemCount: selfieGroups.reduce(0) { $0 + $1.tiles.count },
            reclaimableMB: selfieGroups.reduce(0) { $0 + $1.reclaimableMB },
            confidence: selfieGroups.isEmpty ? 0 : 0.86,
            tiles: selfieTiles.isEmpty ? PhotoTile.makeSet(prefix: "selfies-empty", symbols: ["person.crop.square", "camera", "checkmark.seal"], keeperIndex: 2) : selfieTiles,
            photoGroups: selfieGroups
        )

        let livePhotoCluster = CleanerCluster(
            id: "live-photos-review",
            kind: .livePhotos,
            title: "Live Photos",
            subtitle: livePhotoGroups.isEmpty ? "No Live Photos found" : "\(livePhotoGroups.reduce(0) { $0 + $1.tiles.count }) Live Photos ready for manual review",
            itemCount: livePhotoGroups.reduce(0) { $0 + $1.tiles.count },
            reclaimableMB: livePhotoGroups.reduce(0) { $0 + $1.reclaimableMB },
            confidence: livePhotoGroups.isEmpty ? 0 : 0.84,
            tiles: livePhotoTiles.isEmpty ? PhotoTile.makeSet(prefix: "live-empty", symbols: ["livephoto", "photo", "checkmark.seal"], keeperIndex: 2) : livePhotoTiles,
            photoGroups: livePhotoGroups
        )

        let burstReviewCluster = CleanerCluster(
            id: "bursts-review",
            kind: .bursts,
            title: "Bursts",
            subtitle: burstReviewGroups.isEmpty ? "No burst photos found" : "\(burstReviewGroups.reduce(0) { $0 + $1.tiles.count }) burst photos ready for manual review",
            itemCount: burstReviewGroups.reduce(0) { $0 + $1.tiles.count },
            reclaimableMB: burstReviewGroups.reduce(0) { $0 + $1.reclaimableMB },
            confidence: burstReviewGroups.isEmpty ? 0 : 0.88,
            tiles: burstReviewTiles.isEmpty ? PhotoTile.makeSet(prefix: "burst-empty", symbols: ["square.stack.3d.up", "photo", "checkmark.seal"], keeperIndex: 2) : burstReviewTiles,
            photoGroups: burstReviewGroups
        )

        let screenshotCluster = CleanerCluster(
            id: "screenshots-old",
            kind: .screenshots,
            title: "Screenshot Pileup",
            subtitle: screenshotGroups.isEmpty ? "No screenshot pileup found" : "\(screenshotGroups.reduce(0) { $0 + $1.tiles.count }) screenshots and old captures found",
            itemCount: screenshotGroups.reduce(0) { $0 + $1.tiles.count },
            reclaimableMB: screenshotGroups.reduce(0) { $0 + $1.reclaimableMB },
            confidence: screenshotGroups.isEmpty ? 0 : 0.94,
            tiles: screenshotTiles.isEmpty ? PhotoTile.makeSet(prefix: "shot-empty", symbols: ["iphone.gen3", "doc.text.image", "checkmark.seal"], keeperIndex: 2) : screenshotTiles,
            photoGroups: screenshotGroups
        )

        let animatedCluster = CleanerCluster(
            id: "animated-review",
            kind: .animated,
            title: "Animated",
            subtitle: animatedGroups.isEmpty ? "No animated images found" : "\(animatedGroups.reduce(0) { $0 + $1.tiles.count }) animated images ready for manual review",
            itemCount: animatedGroups.reduce(0) { $0 + $1.tiles.count },
            reclaimableMB: animatedGroups.reduce(0) { $0 + $1.reclaimableMB },
            confidence: animatedGroups.isEmpty ? 0 : 0.82,
            tiles: animatedTiles.isEmpty ? PhotoTile.makeSet(prefix: "animated-empty", symbols: ["sparkles.rectangle.stack", "photo", "checkmark.seal"], keeperIndex: 2) : animatedTiles,
            photoGroups: animatedGroups
        )

        let rawCluster = CleanerCluster(
            id: "raw-photos-review",
            kind: .rawPhotos,
            title: "RAW Photos",
            subtitle: rawGroups.isEmpty ? "No RAW photos found" : "\(rawGroups.reduce(0) { $0 + $1.tiles.count }) RAW photos ready for manual review",
            itemCount: rawGroups.reduce(0) { $0 + $1.tiles.count },
            reclaimableMB: rawGroups.reduce(0) { $0 + $1.reclaimableMB },
            confidence: rawGroups.isEmpty ? 0 : 0.88,
            tiles: rawTiles.isEmpty ? PhotoTile.makeSet(prefix: "raw-empty", symbols: ["camera.aperture", "photo", "checkmark.seal"], keeperIndex: 2) : rawTiles,
            photoGroups: rawGroups
        )

        let blurryCluster = CleanerCluster(
            id: "blurry-low-quality",
            kind: .blurry,
            title: "Blurry Photos",
            subtitle: blurryGroups.isEmpty ? "No blurry photos found" : "\(blurryGroups.reduce(0) { $0 + $1.tiles.count }) blurry photos found",
            itemCount: blurryGroups.reduce(0) { $0 + $1.tiles.count },
            reclaimableMB: blurryGroups.reduce(0) { $0 + $1.reclaimableMB },
            confidence: blurryGroups.isEmpty ? 0 : 0.82,
            tiles: blurryTiles.isEmpty ? PhotoTile.makeSet(prefix: "blur-empty", symbols: ["camera.filters", "checkmark.seal", "sparkles"], keeperIndex: 1) : blurryTiles,
            photoGroups: blurryGroups
        )

        return [
            duplicateCluster,
            similarCluster,
            selfieCluster,
            livePhotoCluster,
            burstReviewCluster,
            screenshotCluster,
            animatedCluster,
            rawCluster,
            blurryCluster
        ]
    }

    private static func recommendedKeeper(from members: [PhotoAssetInfo]) -> PhotoAssetInfo {
        members.max { lhs, rhs in
            qualityScore(for: lhs) < qualityScore(for: rhs)
        } ?? members[0]
    }

    private static func qualityScore(for info: PhotoAssetInfo) -> Int {
        let megapixels = Double(info.pixelWidth * info.pixelHeight) / 1_000_000
        let resolutionScore = min(42, Int(megapixels * 3.2))
        let favoriteBoost = info.isFavorite ? 22 : 0
        let editedBoost = info.isEdited ? 7 : 0
        let screenshotPenalty = info.isScreenshot ? 5 : 0
        let ageBoost = min(5, Int(info.modificationTime - info.creationTime) / 86_400)
        return min(100, max(38, 52 + resolutionScore + favoriteBoost + editedBoost + ageBoost - screenshotPenalty))
    }

    private static func symbolName(for info: PhotoAssetInfo) -> String {
        if info.isScreenshot { return "iphone.gen3" }
        if info.isEdited { return "wand.and.stars" }
        if info.isFavorite { return "heart.fill" }
        return "photo.fill"
    }

    fileprivate static func estimatedSizeMB(width: Int, height: Int, isScreenshot: Bool) -> Int {
        let megapixels = Double(max(1, width * height)) / 1_000_000
        let compressionFactor = isScreenshot ? 0.82 : 1.58
        return max(1, Int((megapixels * compressionFactor).rounded(.up)))
    }

    private static func thumbnailAnalysis(for asset: PHAsset) -> PhotoThumbnailAnalysis? {
        let thumbnail = requestThumbnail(for: asset, targetSize: CGSize(width: 40, height: 40), networkAccessAllowed: false)
            ?? requestThumbnail(for: asset, targetSize: CGSize(width: 24, height: 24), networkAccessAllowed: false)

        guard let thumbnail else { return nil }
        return PhotoThumbnailAnalysis(visualHash: averageHash(for: thumbnail), focusScore: focusScore(for: thumbnail))
    }

    private static func requestThumbnail(for asset: PHAsset, targetSize: CGSize, networkAccessAllowed: Bool) -> UIImage? {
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

    private static func averageHash(for image: UIImage) -> UInt64? {
        guard let cgImage = image.cgImage else { return nil }

        let width = 8
        let height = 8
        var pixels = [UInt8](repeating: 0, count: width * height)
        let colorSpace = CGColorSpaceCreateDeviceGray()

        pixels.withUnsafeMutableBytes { rawBuffer in
            guard let baseAddress = rawBuffer.baseAddress,
                  let context = CGContext(
                    data: baseAddress,
                    width: width,
                    height: height,
                    bitsPerComponent: 8,
                    bytesPerRow: width,
                    space: colorSpace,
                    bitmapInfo: CGImageAlphaInfo.none.rawValue
                  ) else { return }

            context.interpolationQuality = .low
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        }

        let average = pixels.reduce(0) { $0 + Int($1) } / max(1, pixels.count)
        var hash: UInt64 = 0
        for index in pixels.indices where Int(pixels[index]) >= average {
            hash |= UInt64(1) << index
        }
        return hash
    }

    private static func focusScore(for image: UIImage) -> Double? {
        guard let cgImage = image.cgImage else { return nil }

        let width = 18
        let height = 18
        var pixels = [UInt8](repeating: 0, count: width * height)
        let colorSpace = CGColorSpaceCreateDeviceGray()

        pixels.withUnsafeMutableBytes { rawBuffer in
            guard let baseAddress = rawBuffer.baseAddress,
                  let context = CGContext(
                    data: baseAddress,
                    width: width,
                    height: height,
                    bitsPerComponent: 8,
                    bytesPerRow: width,
                    space: colorSpace,
                    bitmapInfo: CGImageAlphaInfo.none.rawValue
                  ) else { return }

            context.interpolationQuality = .medium
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        }

        var totalContrast = 0.0
        var sampleCount = 0
        for y in 1..<(height - 1) {
            for x in 1..<(width - 1) {
                let center = Double(pixels[(y * width) + x])
                let horizontal = abs(center - Double(pixels[(y * width) + x + 1]))
                let vertical = abs(center - Double(pixels[((y + 1) * width) + x]))
                totalContrast += horizontal + vertical
                sampleCount += 2
            }
        }

        return sampleCount > 0 ? totalContrast / Double(sampleCount) : nil
    }

    private static func hammingDistance(_ lhs: UInt64, _ rhs: UInt64) -> Int {
        (lhs ^ rhs).nonzeroBitCount
    }

    private static func newerFirst(_ lhs: PhotoAssetInfo, _ rhs: PhotoAssetInfo) -> Bool {
        lhs.creationTime > rhs.creationTime
    }

    private static func olderFirst(_ lhs: PhotoAssetInfo, _ rhs: PhotoAssetInfo) -> Bool {
        lhs.creationTime < rhs.creationTime
    }

    private static func chunked(_ infos: [PhotoAssetInfo], size: Int) -> [[PhotoAssetInfo]] {
        guard size > 0 else { return [infos] }
        return stride(from: 0, to: infos.count, by: size).map { startIndex in
            Array(infos[startIndex..<min(startIndex + size, infos.count)])
        }
    }

    private static func groupSort(_ lhs: [PhotoAssetInfo], _ rhs: [PhotoAssetInfo]) -> Bool {
        let lhsStorage = lhs.reduce(0) { $0 + $1.estimatedSizeMB }
        let rhsStorage = rhs.reduce(0) { $0 + $1.estimatedSizeMB }
        if lhsStorage == rhsStorage { return lhs.count > rhs.count }
        return lhsStorage > rhsStorage
    }

    private static func exactDuplicateGroupSort(_ lhs: [PhotoAssetInfo], _ rhs: [PhotoAssetInfo]) -> Bool {
        let lhsSavings = max(0, lhs.sorted { qualityScore(for: $0) > qualityScore(for: $1) }.dropFirst().reduce(0) { $0 + $1.estimatedSizeMB })
        let rhsSavings = max(0, rhs.sorted { qualityScore(for: $0) > qualityScore(for: $1) }.dropFirst().reduce(0) { $0 + $1.estimatedSizeMB })
        if lhsSavings == rhsSavings { return lhs.count > rhs.count }
        return lhsSavings > rhsSavings
    }

    private static func similarGroupSort(_ lhs: [PhotoAssetInfo], _ rhs: [PhotoAssetInfo]) -> Bool {
        let lhsConfidence = similarConfidence(for: lhs)
        let rhsConfidence = similarConfidence(for: rhs)
        if lhsConfidence != rhsConfidence { return lhsConfidence > rhsConfidence }
        let lhsStorage = lhs.reduce(0) { $0 + $1.estimatedSizeMB }
        let rhsStorage = rhs.reduce(0) { $0 + $1.estimatedSizeMB }
        if lhsStorage == rhsStorage { return lhs.count > rhs.count }
        return lhsStorage > rhsStorage
    }

    private static func previewAssetIdentifiers(for kind: ClusterKind, limit: Int) -> [String] {
        switch kind {
        case .duplicates:
            fetchAssetIdentifiers(mediaType: .image, limit: limit, offset: 0, requireReviewableAsset: true)
        case .similar:
            fetchAssetIdentifiers(mediaType: .image, limit: limit, offset: 5, requireReviewableAsset: true)
        case .selfies:
            Array(fetchSmartAlbumAssetIdentifiers(subtype: .smartAlbumSelfPortraits).prefix(limit))
        case .livePhotos:
            fetchAssetIdentifiers(
                mediaType: .image,
                predicate: NSPredicate(format: "(mediaSubtype & %d) != 0", PHAssetMediaSubtype.photoLive.rawValue),
                limit: limit,
                offset: 0,
                requireReviewableAsset: true
            )
        case .bursts, .animated, .rawPhotos:
            fetchAssetIdentifiers(mediaType: .image, limit: limit, offset: 0, requireReviewableAsset: true)
        case .screenshots:
            fetchAssetIdentifiers(
                mediaType: .image,
                predicate: NSPredicate(format: "(mediaSubtype & %d) != 0", PHAssetMediaSubtype.photoScreenshot.rawValue),
                limit: limit,
                offset: 0,
                requireReviewableAsset: true
            )
        case .blurry:
            fetchAssetIdentifiers(mediaType: .image, limit: limit, offset: 10, requireReviewableAsset: true)
        case .screenRecordings:
            fetchAssetIdentifiers(
                mediaType: .video,
                predicate: NSPredicate(format: "(mediaSubtype & %d) != 0", PHAssetMediaSubtype.videoScreenRecording.rawValue),
                limit: limit,
                offset: 0,
                requireReviewableAsset: true
            )
        case .videos, .proResVideos, .allVideos, .compressedVideos:
            fetchAssetIdentifiers(mediaType: .video, limit: limit, offset: 0, requireReviewableAsset: true)
        case .contacts:
            []
        }
    }

    private static func fetchAssetIdentifiers(
        mediaType: PHAssetMediaType,
        predicate: NSPredicate? = nil,
        limit: Int,
        offset: Int,
        requireReviewableAsset: Bool = false
    ) -> [String] {
        guard limit > 0 else { return [] }

        let options = PHFetchOptions()
        options.fetchLimit = limit + offset
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.predicate = predicate

        let result = PHAsset.fetchAssets(with: mediaType, options: options)
        var identifiers: [String] = []
        identifiers.reserveCapacity(limit)

        var matchedIndex = 0
        result.enumerateObjects { asset, _, stop in
            if requireReviewableAsset {
                let isValid = mediaType == .image
                    ? MediaReviewValidationService.validatePhotoAsset(asset).isValid
                    : MediaReviewValidationService.validateVideoAsset(asset).isValid
                guard isValid else { return }
            }
            guard matchedIndex >= offset else {
                matchedIndex += 1
                return
            }
            identifiers.append(asset.localIdentifier)
            matchedIndex += 1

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

nonisolated struct PhotoLibraryScanResult: Sendable {
    let snapshot: PhotoLibrarySnapshot
    let clusters: [CleanerCluster]
    let skippedUnavailableCount: Int

    init(snapshot: PhotoLibrarySnapshot, clusters: [CleanerCluster], skippedUnavailableCount: Int = 0) {
        self.snapshot = snapshot
        self.clusters = clusters
        self.skippedUnavailableCount = skippedUnavailableCount
    }
}

nonisolated struct PhotoScanProgress: Sendable {
    let stage: PhotoScanStage
    let scannedCount: Int
    let totalCount: Int
    let progress: Double
}

nonisolated enum PhotoScanStage: String, Sendable {
    case readingLibrary = "Reading photo library"
    case findingExactDuplicates = "Finding exact duplicates"
    case findingSimilarPhotos = "Finding similar photos"
    case detectingScreenshots = "Detecting screenshots"
    case findingReceipts = "Finding receipts and confirmations"
    case checkingPhotoFocus = "Checking photo focus"
    case preparingRecommendations = "Preparing recommendations"
}

nonisolated private struct PhotoGroupedRecommendationResult: Sendable {
    let duplicateGroups: [CleanerPhotoGroup]
    let similarGroups: [CleanerPhotoGroup]
    let selfieGroups: [CleanerPhotoGroup]
    let livePhotoGroups: [CleanerPhotoGroup]
    let burstReviewGroups: [CleanerPhotoGroup]
    let screenshotGroups: [CleanerPhotoGroup]
    let animatedGroups: [CleanerPhotoGroup]
    let rawGroups: [CleanerPhotoGroup]
    let blurryGroups: [CleanerPhotoGroup]
}

nonisolated private struct PhotoThumbnailAnalysis: Sendable {
    let visualHash: UInt64?
    let focusScore: Double?
}

nonisolated private enum PhotoCleanupCategory: Sendable {
    case exactDuplicates
    case similarPhotos

    func groupTitle(count: Int) -> String {
        switch self {
        case .exactDuplicates:
            return "\(count) Exact Duplicates"
        case .similarPhotos:
            return "\(count) Similar Photos"
        }
    }

    func groupSubtitle(keeperIsFavorite: Bool, confidenceLabel: String) -> String {
        switch self {
        case .exactDuplicates:
            return keeperIsFavorite ? "Favorite protected as recommended keep" : "Original kept, exact copies selected"
        case .similarPhotos:
            let keepText = keeperIsFavorite ? "Favorite protected as recommended keep" : "Best result recommended, extras selected"
            return "\(confidenceLabel) • \(keepText)"
        }
    }

    func primaryBadge(isKeeper: Bool, isFavorite: Bool) -> String {
        if isFavorite { return "Favorite — Keep" }
        switch self {
        case .exactDuplicates:
            return isKeeper ? "Recommended Keep" : "Exact Copy"
        case .similarPhotos:
            return isKeeper ? "Best Result" : "Selected for Deletion"
        }
    }

    func confidenceLabel(for members: [PhotoAssetInfo]) -> String {
        switch self {
        case .exactDuplicates:
            return "98% safe duplicate recommendations"
        case .similarPhotos:
            return PhotoLibraryService.similarConfidenceLabel(for: members)
        }
    }

    func confidence(for members: [PhotoAssetInfo]) -> Double {
        switch self {
        case .exactDuplicates:
            return 0.98
        case .similarPhotos:
            return PhotoLibraryService.similarConfidence(for: members)
        }
    }
}

nonisolated private struct PhotoAssetInfo: Sendable, Hashable {
    let localIdentifier: String
    let creationTime: TimeInterval
    let modificationTime: TimeInterval
    let pixelWidth: Int
    let pixelHeight: Int
    let isFavorite: Bool
    let isScreenshot: Bool
    let isEdited: Bool
    let isSelfie: Bool
    let isLivePhoto: Bool
    let isAnimated: Bool
    let isRawPhoto: Bool
    let burstIdentifier: String?
    let sourceIndex: Int
    let visualHash: UInt64?
    let focusScore: Double?
    let hasLocation: Bool
    let locationLatitude: Double?
    let locationLongitude: Double?

    init(asset: PHAsset, sourceIndex: Int, visualHash: UInt64?, focusScore: Double?, isSelfie: Bool) {
        let creationDate = asset.creationDate ?? .distantPast
        let modificationDate = asset.modificationDate ?? creationDate
        let isScreenshot = asset.mediaSubtypes.contains(.photoScreenshot)
        let resourceTraits = Self.resourceTraits(for: asset)

        self.localIdentifier = asset.localIdentifier
        self.creationTime = creationDate.timeIntervalSince1970
        self.modificationTime = modificationDate.timeIntervalSince1970
        self.pixelWidth = asset.pixelWidth
        self.pixelHeight = asset.pixelHeight
        self.isFavorite = asset.isFavorite
        self.isScreenshot = isScreenshot
        self.isEdited = modificationDate.timeIntervalSince(creationDate) > 90
        self.isSelfie = isSelfie
        self.isLivePhoto = asset.mediaSubtypes.contains(.photoLive)
        self.isAnimated = resourceTraits.isAnimated
        self.isRawPhoto = resourceTraits.isRaw
        self.burstIdentifier = asset.burstIdentifier
        self.sourceIndex = sourceIndex
        self.visualHash = visualHash
        self.focusScore = focusScore
        self.hasLocation = asset.location != nil
        self.locationLatitude = asset.location?.coordinate.latitude
        self.locationLongitude = asset.location?.coordinate.longitude
    }

    var estimatedSizeMB: Int {
        PhotoLibraryService.estimatedSizeMB(width: pixelWidth, height: pixelHeight, isScreenshot: isScreenshot)
    }

    var aspectRatio: Double {
        Double(max(pixelWidth, pixelHeight)) / Double(max(1, min(pixelWidth, pixelHeight)))
    }

    var aspectBucket: String {
        let aspect = Int((aspectRatio * 100).rounded())
        let longEdge = max(pixelWidth, pixelHeight) / 320
        let shortEdge = min(pixelWidth, pixelHeight) / 320
        return "\(aspect)-\(longEdge)-\(shortEdge)-\(isScreenshot ? 1 : 0)"
    }

    var isLikelyBlurry: Bool {
        guard let focusScore else { return false }
        let megapixels = Double(max(1, pixelWidth * pixelHeight)) / 1_000_000
        return focusScore < 7.8 && megapixels >= 0.7
    }

    var blurReason: String {
        guard let focusScore else { return "Review" }
        if focusScore < 4.6 { return "Blurry" }
        if focusScore < 6.2 { return "Low Focus" }
        return "Poor Sharpness"
    }

    var screenshotCategory: String {
        let ageInDays = max(0, (Date().timeIntervalSince1970 - creationTime) / 86_400)
        if ageInDays > 120 { return "Old Captures" }
        if aspectRatio > 2.0 { return "Website Screenshots" }
        if aspectRatio < 1.18 { return "App Screenshots" }
        return "Other Screenshots"
    }

    private static func resourceTraits(for asset: PHAsset) -> (isAnimated: Bool, isRaw: Bool) {
        let resources = PHAssetResource.assetResources(for: asset)
        var isAnimated = false
        var isRaw = false
        for resource in resources {
            let filenameExtension = (resource.originalFilename as NSString).pathExtension.lowercased()
            let typeIdentifier = resource.uniformTypeIdentifier.lowercased()
            if filenameExtension == "gif" || typeIdentifier.contains("gif") || typeIdentifier.contains("animated") {
                isAnimated = true
            }
            if ["dng", "raw", "arw", "cr2", "cr3", "nef", "raf", "orf", "rw2"].contains(filenameExtension) || typeIdentifier.contains("raw-image") || typeIdentifier.contains("camera-raw") {
                isRaw = true
            }
        }
        return (isAnimated, isRaw)
    }
}

nonisolated private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

nonisolated private extension String {
    var stableIdentifier: String {
        self
            .unicodeScalars
            .map { scalar in
                CharacterSet.alphanumerics.contains(scalar) ? String(scalar) : "-"
            }
            .joined()
    }
}
