import Foundation
import Observation

nonisolated enum StartupPermissionNeed: Sendable {
    case onboarding
    case dashboard
}

nonisolated private struct CachedScanClusterSummary: Codable, Sendable {
    let id: String
    let kindRawValue: String
    let title: String
    let subtitle: String
    let itemCount: Int
    let reclaimableMB: Int
    let confidence: Double
}

nonisolated private struct CachedScanSummary: Codable, Sendable {
    let savedAt: Date
    let imageCount: Int
    let screenshotCount: Int
    let estimatedStorageInMB: Int
    let previousReclaimableMB: Int?
    let clusters: [CachedScanClusterSummary]
}

nonisolated private struct CachedCompressedVideoRecord: Codable, Sendable {
    let id: String
    let originalAssetIdentifier: String
    let compressedAssetIdentifier: String?
    let displayTitle: String
    let durationText: String
    let originalRecordedDateText: String
    let compressedDate: Date
    let originalSizeMB: Int
    let compressedSizeMB: Int
    let storageSavedMB: Int
    let originalResolution: String
    let compressedResolution: String
    let originalFrameRate: String
    let compressedFrameRate: String
    let originalStillAvailable: Bool
    let originalMovedToRecentlyDeleted: Bool

    var record: CompressedVideoRecord {
        CompressedVideoRecord(
            id: id,
            originalAssetIdentifier: originalAssetIdentifier,
            compressedAssetIdentifier: compressedAssetIdentifier,
            displayTitle: displayTitle,
            durationText: durationText,
            originalRecordedDateText: originalRecordedDateText,
            compressedDate: compressedDate,
            originalSizeMB: originalSizeMB,
            compressedSizeMB: compressedSizeMB,
            storageSavedMB: storageSavedMB,
            originalResolution: originalResolution,
            compressedResolution: compressedResolution,
            originalFrameRate: originalFrameRate,
            compressedFrameRate: compressedFrameRate,
            originalStillAvailable: originalStillAvailable,
            originalMovedToRecentlyDeleted: originalMovedToRecentlyDeleted
        )
    }

    init(record: CompressedVideoRecord) {
        id = record.id
        originalAssetIdentifier = record.originalAssetIdentifier
        compressedAssetIdentifier = record.compressedAssetIdentifier
        displayTitle = record.displayTitle
        durationText = record.durationText
        originalRecordedDateText = record.originalRecordedDateText
        compressedDate = record.compressedDate
        originalSizeMB = record.originalSizeMB
        compressedSizeMB = record.compressedSizeMB
        storageSavedMB = record.storageSavedMB
        originalResolution = record.originalResolution
        compressedResolution = record.compressedResolution
        originalFrameRate = record.originalFrameRate
        compressedFrameRate = record.compressedFrameRate
        originalStillAvailable = record.originalStillAvailable
        originalMovedToRecentlyDeleted = record.originalMovedToRecentlyDeleted
    }
}

@Observable
@MainActor
final class CleanerViewModel {
    var selectedTab: CleanerTab = .clean
    var phase: CleanerPhase = .idle
    var access: PhotoLibraryAccess = PhotoLibraryService.currentAccess()
    var contactAccess: ContactAccess = ContactCleanupService.currentAccess()
    var snapshot: PhotoLibrarySnapshot = .empty
    var scanProgress: Double = 0
    var scanStageText: String = PhotoScanStage.readingLibrary.rawValue
    var isScanWarmupActive: Bool = false
    var scannedPhotoCount: Int = 0
    var totalPhotoScanCount: Int = 0
    var scannedContactCount: Int = 0
    var totalContactScanCount: Int = 0
    var scannedVideoCount: Int = 0
    var totalVideoScanCount: Int = 0
    var selectedCluster: CleanerCluster?
    var reviewPath: [CleanerCluster] = []
    var selectedPhotoIDsByCluster: [String: Set<String>] = [:]
    var selectedContactIDsByCluster: [String: Set<String>] = [:]
    var selectedVideoIDsByCluster: [String: Set<String>] = [:]
    var reviewedClusterIDs: Set<String> = []
    var protectedMemoryIDs: Set<String> = ["vacation", "family"]
    var cleanedMB: Int = 0
    var removedItems: Int = 0
    var pulseSeed: Int = 0
    var lastScanDate: Date?
    var isUsingCachedResults: Bool = false
    var previousReclaimableMB: Int?
    var compressedVideoRecords: [CompressedVideoRecord] = []
    var reviewSkipSummary: MediaReviewSkipSummary = .empty
    @ObservationIgnored private var activeScanTask: Task<Void, Never>?

    var clusters: [CleanerCluster] = []
    let insights: [StorageInsight] = StorageInsight.samples

    var isScanning: Bool {
        phase == .scanning || phase == .requestingAccess
    }

    var hasCompletedScanResults: Bool {
        lastScanDate != nil
    }

    var shouldShowScanResults: Bool {
        isScanning || hasCompletedScanResults
    }

    var totalReclaimableMB: Int {
        clusters
            .filter { !reviewedClusterIDs.contains($0.id) }
            .reduce(0) { partialResult, cluster in
                partialResult + cluster.reclaimableMB
            }
    }

    var totalIssueCount: Int {
        clusters
            .filter { !reviewedClusterIDs.contains($0.id) }
            .reduce(0) { partialResult, cluster in
                partialResult + cluster.itemCount
            }
    }

    var currentReclaimableMB: Int {
        clusters.reduce(0) { partialResult, cluster in
            partialResult + cluster.reclaimableMB
        }
    }

    var reviewedCount: Int {
        reviewedClusterIDs.count
    }

    var reviewClusters: [CleanerCluster] {
        let baseClusters = Self.validReviewClusters(from: Self.deduplicatedReviewClusters(clusters))
        guard let compressedCluster else { return baseClusters }
        if baseClusters.contains(where: { $0.kind == .compressedVideos }) { return baseClusters }
        return Self.validReviewClusters(from: Self.deduplicatedReviewClusters(baseClusters + [compressedCluster]))
    }

    var compressedCluster: CleanerCluster? {
        let validRecords = accessibleCompressedVideoRecords
        guard !validRecords.isEmpty else { return nil }
        let totalCompressedSize = validRecords.reduce(0) { $0 + $1.compressedSizeMB }
        let totalSaved = validRecords.reduce(0) { $0 + $1.storageSavedMB }
        let videos = validRecords.map { record in
            VideoCleanupItem(
                id: record.id,
                assetIdentifier: record.compressedAssetIdentifier ?? record.originalAssetIdentifier,
                displayTitle: record.displayTitle,
                durationText: record.durationText,
                durationSeconds: 0,
                originalSizeMB: record.originalSizeMB,
                balancedCompressedSizeMB: record.compressedSizeMB,
                resolutionLabel: record.compressedResolution,
                frameRateLabel: record.compressedFrameRate,
                createdAtText: record.compressedDate.formatted(date: .abbreviated, time: .omitted),
                recordedDateText: record.originalRecordedDateText,
                recordedTimeText: "Compressed copy",
                locationText: "Not available",
                locationShortText: "Not available",
                locationSortKey: "~Location Not Available",
                rawCoordinatesText: nil,
                locationLatitude: nil,
                locationLongitude: nil,
                fileTypeLabel: "Compressed Video",
                isSelectedByDefault: false,
                isFavorite: false,
                isProtected: true,
                isRecommendedDeletion: false,
                badges: [record.statusText, "Saved \(record.storageSavedMB.storageFormatted)"],
                cleanupAction: "Manage compressed copy",
                creationTime: record.compressedDate.timeIntervalSince1970,
                hasLocation: false
            )
        }
        return CleanerCluster(
            id: "compressed-by-app",
            kind: .compressedVideos,
            title: "Compressed by App",
            subtitle: "Review videos compressed by Memory Cleaner AI",
            itemCount: validRecords.count,
            reclaimableMB: totalSaved,
            confidence: 1,
            tiles: videos.map { video in
                PhotoTile(
                    id: video.id,
                    symbolName: "play.rectangle.fill",
                    qualityScore: 95,
                    isKeeper: true,
                    assetIdentifier: video.assetIdentifier,
                    estimatedSizeMB: video.balancedSavingsMB,
                    isFavorite: false,
                    isScreenshot: false,
                    isEdited: false,
                    isLowerQuality: false,
                    primaryBadge: video.cleanupAction,
                    creationTime: video.creationTime,
                    hasLocation: video.hasLocation,
                    locationLatitude: video.locationLatitude,
                    locationLongitude: video.locationLongitude
                )
            },
            videoGroups: [
                VideoCleanupGroup(
                    id: "compressed-by-app-group",
                    title: "Compressed by App",
                    subtitle: "\(validRecords.count) compressed copies • \(totalCompressedSize.storageFormatted) stored • \(totalSaved.storageFormatted) saved",
                    videos: videos,
                    suggestedAction: "Manage compressed copies",
                    confidence: 1
                )
            ],
            videoSummary: VideoScanSummary(
                videosScanned: validRecords.count,
                largeVideosFound: validRecords.count,
                selectedForCompressionCount: 0,
                selectedForDeletionCount: 0,
                originalStorageMB: validRecords.reduce(0) { $0 + $1.originalSizeMB },
                estimatedStorageAfterCompressionMB: totalCompressedSize,
                estimatedSavingsMB: totalSaved,
                estimatedReductionPercent: totalSaved > 0 ? Double(totalSaved) / Double(max(1, validRecords.reduce(0) { $0 + $1.originalSizeMB })) : 0
            )
        )
    }

    var accessibleCompressedVideoRecords: [CompressedVideoRecord] {
        let identifiers = compressedVideoRecords.compactMap(\.compressedAssetIdentifier)
        let accessibleIdentifiers = VideoLibraryService.accessibleVideoIdentifiers(from: identifiers)
        return compressedVideoRecords.filter { record in
            guard let compressedAssetIdentifier = record.compressedAssetIdentifier else { return false }
            return accessibleIdentifiers.contains(compressedAssetIdentifier)
        }
    }

    var storageUsageProgress: Double {
        min(0.94, Double(snapshot.estimatedStorageInMB) / 90000)
    }

    var launchStatusText: String {
        if isScanning { return displayScanProgressDetail }
        if let lastScanDate {
            return "Last scanned \(lastScanDate.formatted(date: .omitted, time: .shortened))"
        }
        return "Ready to scan your library. Memory Cleaner AI will review photos, videos, screenshots, and contacts only after you start."
    }

    var needsPhotoPermissionAttention: Bool {
        access == .notDetermined || access == .limited || access == .denied || access == .restricted
    }

    var needsContactPermissionAttention: Bool {
        contactAccess == .notDetermined || contactAccess == .denied || contactAccess == .restricted
    }

    var scanProgressDetail: String {
        guard isScanning else { return access.displayMessage }
        if totalContactScanCount > 0 || scanStageText.localizedCaseInsensitiveContains("contact") || scanStageText.localizedCaseInsensitiveContains("duplicate names") || scanStageText.localizedCaseInsensitiveContains("phone numbers") || scanStageText.localizedCaseInsensitiveContains("email addresses") {
            guard totalContactScanCount > 0 else { return scanStageText }
            return "\(scanStageText) • \(scannedContactCount.compactCountFormatted)/\(totalContactScanCount.compactCountFormatted)"
        }
        if totalVideoScanCount > 0 || scanStageText.localizedCaseInsensitiveContains("video") || scanStageText.localizedCaseInsensitiveContains("compression") {
            guard totalVideoScanCount > 0 else { return scanStageText }
            return "\(scanStageText) • \(scannedVideoCount.compactCountFormatted)/\(totalVideoScanCount.compactCountFormatted)"
        }
        guard totalPhotoScanCount > 0 else { return scanStageText }
        return "\(scanStageText) • \(scannedPhotoCount.compactCountFormatted)/\(totalPhotoScanCount.compactCountFormatted)"
    }

    var displayScanProgressDetail: String {
        guard isScanning else { return access.displayMessage }
        if isScanWarmupActive { return "Preparing your scan…" }
        return scanProgressDetail
    }

    var displayScanProgress: Double {
        guard isScanning else { return scanProgress }
        return isScanWarmupActive ? max(scanProgress, 0.02) : scanProgress
    }

    func selectTab(_ tab: CleanerTab) {
        guard selectedTab != tab else { return }
        selectedTab = tab
    }

    func goToCleanHome() {
        reviewPath.removeAll()
        selectedCluster = nil
        selectedTab = .clean
        pulseSeed += 1
    }

    func refreshAccess() {
        access = PhotoLibraryService.currentAccess()
        contactAccess = ContactCleanupService.currentAccess()
    }

    func prepareForLaunch() async {
        refreshAccess()
        loadProtectedMemoryIDs()
        loadCachedCompressedVideoRecords()
        loadCachedScanResults()

        if phase == .idle {
            phase = .ready
        }
    }

    func permissionNeedForLaunch(hasCompletedPermissionOnboarding: Bool) -> StartupPermissionNeed {
        refreshAccess()
        let hasUndecidedPermission = access == .notDetermined || contactAccess == .notDetermined
        guard !hasCompletedPermissionOnboarding && hasUndecidedPermission else { return .dashboard }
        return .onboarding
    }

    func requestStartupPermissions() async {
        phase = .requestingAccess
        scanStageText = "Connecting your library"
        pulseSeed += 1

        if access == .notDetermined {
            access = await PhotoLibraryService.requestAccess()
        } else {
            access = PhotoLibraryService.currentAccess()
        }

        if contactAccess == .notDetermined {
            contactAccess = await ContactCleanupService.requestAccess()
        } else {
            contactAccess = ContactCleanupService.currentAccess()
        }

        phase = .ready
    }

    func requestPhotoAccessOnly() async {
        guard !isScanning else { return }
        pulseSeed += 1

        if access == .notDetermined {
            access = await PhotoLibraryService.requestAccess()
        } else {
            access = PhotoLibraryService.currentAccess()
        }

        phase = .ready
    }

    func requestContactAccessOnly() async {
        guard !isScanning else { return }
        pulseSeed += 1

        if contactAccess == .notDetermined {
            contactAccess = await ContactCleanupService.requestAccess()
        } else {
            contactAccess = ContactCleanupService.currentAccess()
        }

        phase = .ready
    }

    func startScanFromUserAction(isAutomaticRefresh: Bool = false) {
        guard prepareImmediateScanFeedback() else { return }
        activeScanTask?.cancel()
        activeScanTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await self.runSmartScanAfterFeedback(isAutomaticRefresh: isAutomaticRefresh)
            self.activeScanTask = nil
        }
    }

    func startSmartScan(isAutomaticRefresh: Bool = false) async {
        guard prepareImmediateScanFeedback() else { return }
        await runSmartScanAfterFeedback(isAutomaticRefresh: isAutomaticRefresh)
    }

    @discardableResult
    private func prepareImmediateScanFeedback() -> Bool {
        guard !isScanning else {
            scanStageText = "Scan already running"
            pulseSeed += 1
            return false
        }

        phase = .scanning
        isScanWarmupActive = true
        scanProgress = 0.02
        scanStageText = "Preparing your scan…"
        scannedPhotoCount = 0
        totalPhotoScanCount = 0
        scannedContactCount = 0
        totalContactScanCount = 0
        scannedVideoCount = 0
        totalVideoScanCount = 0
        pulseSeed += 1
        return true
    }

    private func runSmartScanAfterFeedback(isAutomaticRefresh: Bool) async {
        await allowScanFeedbackToRender()
        guard !Task.isCancelled else { return }
        await performSmartScan(isAutomaticRefresh: isAutomaticRefresh)
    }

    private func allowScanFeedbackToRender() async {
        await Task.yield()
        try? await Task.sleep(for: .milliseconds(520))
        await Task.yield()
    }

    private func performSmartScan(isAutomaticRefresh: Bool) async {
        scanStageText = "Preparing your scan…"
        scanProgress = max(scanProgress, 0.03)
        phase = .requestingAccess

        if access == .notDetermined && !isAutomaticRefresh {
            access = await PhotoLibraryService.requestAccess()
        } else {
            access = PhotoLibraryService.currentAccess()
        }

        if contactAccess == .notDetermined && !isAutomaticRefresh {
            contactAccess = await ContactCleanupService.requestAccess()
        } else {
            contactAccess = ContactCleanupService.currentAccess()
        }

        guard access.canRead || contactAccess.canRead else {
            phase = .ready
            isScanWarmupActive = false
            scanProgress = 0
            scanStageText = "Scan Could Not Start"
            pulseSeed += 1
            return
        }

        phase = .scanning
        isScanWarmupActive = false
        scanStageText = PhotoScanStage.readingLibrary.rawValue
        scanProgress = 0.04
        await Task.yield()

        let photoResult: PhotoLibraryScanResult
        if access.canRead {
            photoResult = await PhotoLibraryService.scanFullLibrary { [weak self] progress in
                guard let self else { return }
                self.scanStageText = progress.stage.rawValue
                self.scannedPhotoCount = progress.scannedCount
                self.totalPhotoScanCount = progress.totalCount
                self.scanProgress = min(0.55, progress.progress * 0.55)
            }
        } else {
            photoResult = PhotoLibraryScanResult(snapshot: snapshot, clusters: CleanerCluster.samples.filter { $0.kind != .contacts })
        }

        scanStageText = VideoScanStage.readingLibrary.rawValue
        scanProgress = max(scanProgress, 0.56)

        let videoResult: VideoScanResult
        if access.canRead {
            videoResult = await VideoLibraryService.scanAllVideos { [weak self] progress in
                guard let self else { return }
                self.scanStageText = progress.stage.rawValue
                self.scannedVideoCount = progress.scannedCount
                self.totalVideoScanCount = progress.totalCount
                self.scanProgress = 0.55 + (progress.progress * 0.23)
            }
        } else {
            videoResult = VideoScanResult(summary: .empty, groups: [])
        }

        scanStageText = ContactScanStage.readingContacts.rawValue
        scanProgress = max(scanProgress, 0.80)

        let contactResult: ContactScanResult
        if contactAccess.canRead {
            contactResult = await ContactCleanupService.scanAllContacts { [weak self] progress in
                guard let self else { return }
                self.scanStageText = progress.stage.rawValue
                self.scannedContactCount = progress.scannedCount
                self.totalContactScanCount = progress.totalCount
                self.scanProgress = 0.78 + (progress.progress * 0.22)
            }
        } else {
            contactResult = ContactScanResult(summary: .empty, groups: [])
        }

        let videoClusters = VideoLibraryService.makeReviewClusters(from: videoResult, access: access)
        let contactCluster = ContactCleanupService.makeCluster(from: contactResult, access: contactAccess)
        let previousScanTotal = currentReclaimableMB
        snapshot = photoResult.snapshot
        let scannedClusters = photoResult.clusters.filter { $0.kind != .contacts && !$0.kind.isVideoReview } + videoClusters + [contactCluster]
        let protectedFilteredClusters = Self.applyingProtectedMemoryRules(
            to: Self.deduplicatedReviewClusters(scannedClusters),
            protectedMemoryIDs: protectedMemoryIDs
        )
        clusters = Self.validReviewClusters(from: protectedFilteredClusters)
        reviewSkipSummary = MediaReviewSkipSummary(unavailablePhotoCount: photoResult.skippedUnavailableCount, unavailableVideoCount: videoResult.skippedUnavailableCount)
        previousReclaimableMB = previousScanTotal
        if !isAutomaticRefresh {
            reviewedClusterIDs.removeAll()
            selectedPhotoIDsByCluster.removeAll()
            selectedContactIDsByCluster.removeAll()
            selectedVideoIDsByCluster.removeAll()
            reviewPath.removeAll()
        }
        PhotoLibraryService.preheatThumbnails(for: clusters)
        isScanWarmupActive = false
        scanProgress = 1
        phase = .ready
        lastScanDate = Date()
        isUsingCachedResults = false
        persistCachedScanResults()
        pulseSeed += 1
    }

    func openReview(_ cluster: CleanerCluster) {
        selectedCluster = cluster
        guard reviewPath.last?.id != cluster.id else { return }
        reviewPath.append(cluster)
    }

    func completeReview(for cluster: CleanerCluster) {
        reviewedClusterIDs.insert(cluster.id)
        cleanedMB += cluster.reclaimableMB
        removedItems += max(0, cluster.itemCount - 1)
        selectedCluster = nil
        selectedPhotoIDsByCluster[cluster.id] = nil
        selectedContactIDsByCluster[cluster.id] = nil
        selectedVideoIDsByCluster[cluster.id] = nil
        reviewPath.removeAll { $0.id == cluster.id }
        phase = reviewedClusterIDs.count == clusters.count ? .cleaned : .ready
        pulseSeed += 1
    }

    func applyDeletedMediaAssets(assetIdentifiers: Set<String>, cleanedStorageMB: Int, itemCount: Int) {
        guard !assetIdentifiers.isEmpty else { return }
        clusters = Self.validReviewClusters(from: clusters.compactMap { cluster in
            Self.removingMediaAssets(assetIdentifiers, from: cluster)
        })
        selectedPhotoIDsByCluster = selectedPhotoIDsByCluster.mapValues { selectedIDs in
            selectedIDs.filter { selectedID in !assetIdentifiers.contains(selectedID) }
        }
        selectedVideoIDsByCluster = selectedVideoIDsByCluster.mapValues { selectedIDs in
            selectedIDs.filter { selectedID in !assetIdentifiers.contains(selectedID) }
        }
        if let selectedCluster {
            self.selectedCluster = Self.removingMediaAssets(assetIdentifiers, from: selectedCluster)
        }
        cleanedMB += max(0, cleanedStorageMB)
        removedItems += max(0, itemCount)
        previousReclaimableMB = currentReclaimableMB
        persistCachedScanResults()
        pulseSeed += 1
    }

    func applyMergedContactIdentifiers(_ contactIdentifiers: Set<String>) {
        applyRemovedContactIdentifiers(contactIdentifiers)
    }

    func applyDeletedContactIdentifier(_ contactIdentifier: String) {
        applyRemovedContactIdentifiers([contactIdentifier])
    }

    private func applyRemovedContactIdentifiers(_ contactIdentifiers: Set<String>) {
        guard !contactIdentifiers.isEmpty else { return }
        clusters = Self.validReviewClusters(from: clusters.compactMap { cluster in
            Self.removingContactIdentifiers(contactIdentifiers, from: cluster)
        })
        selectedContactIDsByCluster.removeAll()
        if let selectedCluster {
            self.selectedCluster = Self.removingContactIdentifiers(contactIdentifiers, from: selectedCluster)
        }
        removedItems += contactIdentifiers.count
        persistCachedScanResults()
        pulseSeed += 1
    }

    func photoSelection(for clusterID: String, defaultIDs: Set<String>) -> Set<String> {
        selectedPhotoIDsByCluster[clusterID] ?? defaultIDs
    }

    func contactSelection(for clusterID: String, defaultIDs: Set<String>) -> Set<String> {
        selectedContactIDsByCluster[clusterID] ?? defaultIDs
    }

    func videoSelection(for clusterID: String, defaultIDs: Set<String>) -> Set<String> {
        selectedVideoIDsByCluster[clusterID] ?? defaultIDs
    }

    func savePhotoSelection(_ selectedIDs: Set<String>, for clusterID: String) {
        selectedPhotoIDsByCluster[clusterID] = selectedIDs
    }

    func saveContactSelection(_ selectedIDs: Set<String>, for clusterID: String) {
        selectedContactIDsByCluster[clusterID] = selectedIDs
    }

    func saveVideoSelection(_ selectedIDs: Set<String>, for clusterID: String) {
        selectedVideoIDsByCluster[clusterID] = selectedIDs
    }

    func refreshDuplicateContactsOnly() async {
        contactAccess = ContactCleanupService.currentAccess()
        guard contactAccess.canRead else { return }
        let contactResult = await ContactCleanupService.scanAllContacts { _ in }
        let contactCluster = ContactCleanupService.makeCluster(from: contactResult, access: contactAccess)
        clusters = Self.validReviewClusters(from: Self.deduplicatedReviewClusters(clusters.filter { $0.kind != .contacts } + [contactCluster]))
        if selectedCluster?.kind == .contacts {
            selectedCluster = contactCluster.contactGroups.isEmpty ? nil : contactCluster
        }
        selectedContactIDsByCluster.removeAll()
        lastScanDate = Date()
        persistCachedScanResults()
        pulseSeed += 1
    }

    func restoreDemo() {
        reviewedClusterIDs.removeAll()
        selectedPhotoIDsByCluster.removeAll()
        selectedContactIDsByCluster.removeAll()
        selectedVideoIDsByCluster.removeAll()
        reviewPath.removeAll()
        previousReclaimableMB = currentReclaimableMB
        clusters = Self.validReviewClusters(from: Self.deduplicatedReviewClusters(CleanerCluster.samples))
        reviewSkipSummary = .empty
        cleanedMB = 0
        removedItems = 0
        phase = .ready
        isScanWarmupActive = false
        scanProgress = 1
        scanStageText = PhotoScanStage.readingLibrary.rawValue
        scannedPhotoCount = 0
        totalPhotoScanCount = 0
        scannedContactCount = 0
        totalContactScanCount = 0
        scannedVideoCount = 0
        totalVideoScanCount = 0
        pulseSeed += 1
    }

    func recordCompressedVideos(_ results: [SavedCompressedVideoResult], moveOriginalToRecentlyDeleted: Bool) {
        let newRecords = results.map { result in
            CompressedVideoRecord(
                id: result.id,
                originalAssetIdentifier: result.originalVideo.assetIdentifier,
                compressedAssetIdentifier: result.compressedAssetIdentifier,
                displayTitle: result.originalVideo.displayTitle,
                durationText: result.originalVideo.durationText,
                originalRecordedDateText: result.originalVideo.recordedDateText,
                compressedDate: Date(),
                originalSizeMB: result.originalVideo.originalSizeMB,
                compressedSizeMB: result.compressedSizeMB,
                storageSavedMB: result.storageSavedMB,
                originalResolution: result.originalVideo.resolutionLabel,
                compressedResolution: result.compressedResolution,
                originalFrameRate: result.originalVideo.frameRateLabel,
                compressedFrameRate: result.compressedFrameRate,
                originalStillAvailable: !moveOriginalToRecentlyDeleted,
                originalMovedToRecentlyDeleted: moveOriginalToRecentlyDeleted
            )
        }

        for record in newRecords where !compressedVideoRecords.contains(where: { $0.originalAssetIdentifier == record.originalAssetIdentifier && $0.compressedAssetIdentifier == record.compressedAssetIdentifier }) {
            compressedVideoRecords.append(record)
        }
        persistCompressedVideoRecords()
        pulseSeed += 1
    }

    func recordCompressedVideoResult(_ result: SavedCompressedVideoResult, moveOriginalToRecentlyDeleted: Bool) {
        recordCompressedVideos([result], moveOriginalToRecentlyDeleted: moveOriginalToRecentlyDeleted)
    }

    func removeCompressedVideoRecord(_ record: CompressedVideoRecord) {
        compressedVideoRecords.removeAll { $0.id == record.id }
        persistCompressedVideoRecords()
        pulseSeed += 1
    }

    func markCompressedOriginalMovedToRecentlyDeleted(originalAssetIdentifier: String) {
        compressedVideoRecords = compressedVideoRecords.map { record in
            guard record.originalAssetIdentifier == originalAssetIdentifier else { return record }
            return CompressedVideoRecord(
                id: record.id,
                originalAssetIdentifier: record.originalAssetIdentifier,
                compressedAssetIdentifier: record.compressedAssetIdentifier,
                displayTitle: record.displayTitle,
                durationText: record.durationText,
                originalRecordedDateText: record.originalRecordedDateText,
                compressedDate: record.compressedDate,
                originalSizeMB: record.originalSizeMB,
                compressedSizeMB: record.compressedSizeMB,
                storageSavedMB: record.storageSavedMB,
                originalResolution: record.originalResolution,
                compressedResolution: record.compressedResolution,
                originalFrameRate: record.originalFrameRate,
                compressedFrameRate: record.compressedFrameRate,
                originalStillAvailable: false,
                originalMovedToRecentlyDeleted: true
            )
        }
        persistCompressedVideoRecords()
        pulseSeed += 1
    }

    private func loadCachedScanResults() {
        guard let data = UserDefaults.standard.data(forKey: Self.cachedScanSummaryKey),
              let cachedSummary = try? JSONDecoder().decode(CachedScanSummary.self, from: data) else {
            return
        }

        lastScanDate = cachedSummary.savedAt
        isUsingCachedResults = true
        previousReclaimableMB = cachedSummary.previousReclaimableMB
        snapshot = PhotoLibrarySnapshot(
            imageCount: cachedSummary.imageCount,
            screenshotCount: cachedSummary.screenshotCount,
            estimatedStorageInMB: cachedSummary.estimatedStorageInMB
        )
        clusters = Self.validReviewClusters(from: Self.deduplicatedReviewClusters(cachedSummary.clusters.compactMap { summary in
            guard let kind = ClusterKind(rawValue: summary.kindRawValue) else { return nil }
            return CleanerCluster(
                id: Self.canonicalClusterID(for: kind, originalID: summary.id),
                kind: kind,
                title: summary.title,
                subtitle: summary.subtitle,
                itemCount: summary.itemCount,
                reclaimableMB: summary.reclaimableMB,
                confidence: summary.confidence,
                tiles: Self.cachedPreviewTiles(for: kind),
                contactsSummary: kind == .contacts ? ContactsScanSummary(
                    duplicateGroupCount: summary.itemCount,
                    contactsReviewed: summary.itemCount,
                    recommendedMergeCount: summary.itemCount,
                    incompleteContactCount: 0,
                    emptyContactCount: 0,
                    cleanupActionCount: summary.itemCount
                ) : .empty,
                videoSummary: kind.isVideoReview ? VideoScanSummary(
                    videosScanned: summary.itemCount,
                    largeVideosFound: summary.itemCount,
                    selectedForCompressionCount: 0,
                    selectedForDeletionCount: 0,
                    originalStorageMB: summary.reclaimableMB,
                    estimatedStorageAfterCompressionMB: max(0, summary.reclaimableMB / 2),
                    estimatedSavingsMB: summary.reclaimableMB,
                    estimatedReductionPercent: summary.confidence
                ) : .empty
            )
        }))
    }

    private func persistCachedScanResults() {
        let summary = CachedScanSummary(
            savedAt: lastScanDate ?? Date(),
            imageCount: snapshot.imageCount,
            screenshotCount: snapshot.screenshotCount,
            estimatedStorageInMB: snapshot.estimatedStorageInMB,
            previousReclaimableMB: previousReclaimableMB,
            clusters: clusters.map { cluster in
                CachedScanClusterSummary(
                    id: cluster.id,
                    kindRawValue: cluster.kind.rawValue,
                    title: cluster.title,
                    subtitle: cluster.subtitle,
                    itemCount: cluster.itemCount,
                    reclaimableMB: cluster.reclaimableMB,
                    confidence: cluster.confidence
                )
            }
        )

        guard let data = try? JSONEncoder().encode(summary) else { return }
        UserDefaults.standard.set(data, forKey: Self.cachedScanSummaryKey)
    }

    private func loadCachedCompressedVideoRecords() {
        guard let data = UserDefaults.standard.data(forKey: Self.compressedVideoRecordsKey),
              let cachedRecords = try? JSONDecoder().decode([CachedCompressedVideoRecord].self, from: data) else {
            return
        }
        compressedVideoRecords = cachedRecords.map(\.record)
    }

    private func persistCompressedVideoRecords() {
        let cachedRecords = compressedVideoRecords.map(CachedCompressedVideoRecord.init(record:))
        guard let data = try? JSONEncoder().encode(cachedRecords) else { return }
        UserDefaults.standard.set(data, forKey: Self.compressedVideoRecordsKey)
    }

    private func loadProtectedMemoryIDs() {
        guard let storedIDs = UserDefaults.standard.array(forKey: Self.protectedMemoryIDsKey) as? [String] else { return }
        protectedMemoryIDs = Set(storedIDs)
    }

    private func persistProtectedMemoryIDs() {
        UserDefaults.standard.set(Array(protectedMemoryIDs).sorted(), forKey: Self.protectedMemoryIDsKey)
    }

    private static var protectedMemoryIDsKey: String {
        "memoryCleanerAI.protectedMemoryIDs.v1"
    }

    private static var compressedVideoRecordsKey: String {
        "memoryCleanerAI.compressedVideoRecords.v1"
    }

    private static var cachedScanSummaryKey: String {
        "memoryCleanerAI.cachedScanSummary.v1"
    }

    private static func cachedPreviewTiles(for kind: ClusterKind) -> [PhotoTile] {
        CleanerCluster.samples.first { $0.kind == kind }?.tiles ?? []
    }

    private static func applyingProtectedMemoryRules(to clusters: [CleanerCluster], protectedMemoryIDs: Set<String>) -> [CleanerCluster] {
        guard !protectedMemoryIDs.isEmpty else { return clusters }
        return clusters.compactMap { cluster in
            applyingProtectedMemoryRules(to: cluster, protectedMemoryIDs: protectedMemoryIDs)
        }
    }

    private static func applyingProtectedMemoryRules(to cluster: CleanerCluster, protectedMemoryIDs: Set<String>) -> CleanerCluster? {
        if shouldHideEntireCluster(cluster.kind, protectedMemoryIDs: protectedMemoryIDs) {
            return nil
        }

        switch cluster.kind {
        case .duplicates, .similar, .selfies, .livePhotos, .bursts, .screenshots, .animated, .rawPhotos, .blurry:
            let filteredGroups = cluster.photoGroups.compactMap { group -> CleanerPhotoGroup? in
                let filteredTiles = group.tiles.filter { tile in
                    !isProtectedByMemoryRules(tile, clusterKind: cluster.kind, groupTitle: group.title, protectedMemoryIDs: protectedMemoryIDs)
                }
                switch cluster.kind {
                case .duplicates, .similar:
                    guard filteredTiles.count >= 2 else { return nil }
                default:
                    guard !filteredTiles.isEmpty else { return nil }
                }
                let keeperID = filteredTiles.contains(where: { $0.id == group.recommendedKeeperID }) ? group.recommendedKeeperID : (filteredTiles.first(where: \.isKeeper)?.id ?? filteredTiles[0].id)
                let reclaimableMB = filteredTiles.filter { (cluster.kind.isManualPhotoReview || $0.id != keeperID) && !$0.isFavorite }.reduce(0) { $0 + $1.estimatedSizeMB }
                return CleanerPhotoGroup(
                    id: group.id,
                    title: group.title,
                    subtitle: group.subtitle,
                    tiles: filteredTiles,
                    recommendedKeeperID: keeperID,
                    reclaimableMB: reclaimableMB,
                    confidence: group.confidence
                )
            }
            guard !filteredGroups.isEmpty else { return nil }
            return photoCluster(cluster, groups: filteredGroups)
        case .videos, .screenRecordings, .proResVideos, .allVideos, .compressedVideos:
            let filteredGroups = cluster.videoGroups.compactMap { group -> VideoCleanupGroup? in
                let filteredVideos = group.videos.filter { video in
                    !isProtectedByMemoryRules(video, clusterKind: cluster.kind, protectedMemoryIDs: protectedMemoryIDs)
                }
                guard !filteredVideos.isEmpty else { return nil }
                return VideoCleanupGroup(id: group.id, title: group.title, subtitle: group.subtitle, videos: filteredVideos, suggestedAction: group.suggestedAction, confidence: group.confidence)
            }
            guard !filteredGroups.isEmpty else { return nil }
            return videoCluster(cluster, groups: filteredGroups)
        case .contacts:
            return cluster
        }
    }

    private static func shouldHideEntireCluster(_ kind: ClusterKind, protectedMemoryIDs: Set<String>) -> Bool {
        if protectedMemoryIDs.contains("family"), kind == .selfies { return true }
        if protectedMemoryIDs.contains("documents"), kind == .screenshots || kind == .screenRecordings { return true }
        return false
    }

    private static func isProtectedByMemoryRules(_ tile: PhotoTile, clusterKind: ClusterKind, groupTitle: String, protectedMemoryIDs: Set<String>) -> Bool {
        if tile.isFavorite || tile.isKeeper { return true }
        if protectedMemoryIDs.contains("vacation"), tile.hasLocation { return true }
        if protectedMemoryIDs.contains("family"), clusterKind == .selfies || tile.symbolName.localizedCaseInsensitiveContains("person") { return true }
        if protectedMemoryIDs.contains("pets"), tile.symbolName.localizedCaseInsensitiveContains("pawprint") || groupTitle.localizedCaseInsensitiveContains("pet") || (tile.primaryBadge?.localizedCaseInsensitiveContains("pet") ?? false) { return true }
        if protectedMemoryIDs.contains("documents"), tile.isScreenshot || groupTitle.localizedCaseInsensitiveContains("document") || (tile.primaryBadge?.localizedCaseInsensitiveContains("receipt") ?? false) || (tile.primaryBadge?.localizedCaseInsensitiveContains("confirmation") ?? false) { return true }
        return false
    }

    private static func isProtectedByMemoryRules(_ video: VideoCleanupItem, clusterKind: ClusterKind, protectedMemoryIDs: Set<String>) -> Bool {
        if video.isFavorite || video.isProtected { return true }
        if protectedMemoryIDs.contains("vacation"), video.hasLocation { return true }
        if protectedMemoryIDs.contains("documents"), clusterKind == .screenRecordings || video.badges.contains(where: { $0.localizedCaseInsensitiveContains("screen") || $0.localizedCaseInsensitiveContains("record") }) { return true }
        if protectedMemoryIDs.contains("family"), video.displayTitle.localizedCaseInsensitiveContains("family") { return true }
        if protectedMemoryIDs.contains("pets"), video.displayTitle.localizedCaseInsensitiveContains("pet") { return true }
        return false
    }

    private static func removingMediaAssets(_ assetIdentifiers: Set<String>, from cluster: CleanerCluster) -> CleanerCluster? {
        guard !assetIdentifiers.isEmpty else { return cluster }
        switch cluster.kind {
        case .duplicates, .similar, .selfies, .livePhotos, .bursts, .screenshots, .animated, .rawPhotos, .blurry:
            let filteredGroups = cluster.photoGroups.compactMap { group -> CleanerPhotoGroup? in
                let remainingTiles = group.tiles.filter { tile in
                    guard let assetIdentifier = tile.assetIdentifier else { return true }
                    return !assetIdentifiers.contains(assetIdentifier)
                }
                switch cluster.kind {
                case .duplicates, .similar:
                    guard remainingTiles.count >= 2 else { return nil }
                default:
                    guard !remainingTiles.isEmpty else { return nil }
                }
                let keeperID = remainingTiles.contains(where: { $0.id == group.recommendedKeeperID }) ? group.recommendedKeeperID : (remainingTiles.first(where: \.isKeeper)?.id ?? remainingTiles[0].id)
                return CleanerPhotoGroup(
                    id: group.id,
                    title: group.title,
                    subtitle: group.subtitle,
                    tiles: remainingTiles,
                    recommendedKeeperID: keeperID,
                    reclaimableMB: remainingTiles.filter { $0.id != keeperID && !$0.isFavorite }.reduce(0) { $0 + $1.estimatedSizeMB },
                    confidence: group.confidence
                )
            }
            guard !filteredGroups.isEmpty else { return nil }
            return photoCluster(cluster, groups: filteredGroups)
        case .videos, .screenRecordings, .proResVideos, .allVideos, .compressedVideos:
            let filteredGroups = cluster.videoGroups.compactMap { group -> VideoCleanupGroup? in
                let remainingVideos = group.videos.filter { !assetIdentifiers.contains($0.assetIdentifier) }
                guard !remainingVideos.isEmpty else { return nil }
                return VideoCleanupGroup(id: group.id, title: group.title, subtitle: group.subtitle, videos: remainingVideos, suggestedAction: group.suggestedAction, confidence: group.confidence)
            }
            guard !filteredGroups.isEmpty else { return nil }
            return videoCluster(cluster, groups: filteredGroups)
        case .contacts:
            return cluster
        }
    }

    private static func removingContactIdentifiers(_ contactIdentifiers: Set<String>, from cluster: CleanerCluster) -> CleanerCluster? {
        guard cluster.kind == .contacts, !contactIdentifiers.isEmpty else { return cluster }
        let groups = cluster.contactGroups.compactMap { group -> ContactCleanupGroup? in
            let remainingContacts = group.contacts.filter { !contactIdentifiers.contains($0.contactIdentifier) }
            guard remainingContacts.count >= 2 else { return nil }
            return ContactCleanupGroup(
                id: group.id,
                title: "\(remainingContacts.count) Duplicate Contacts",
                subtitle: group.subtitle,
                contacts: remainingContacts,
                recommendedKeeperID: remainingContacts.first(where: \.isKeeper)?.contactIdentifier ?? remainingContacts.max { $0.qualityScore < $1.qualityScore }?.contactIdentifier,
                suggestedAction: group.suggestedAction,
                confidence: group.confidence,
                matchReason: group.matchReason
            )
        }
        let itemCount = Set(groups.flatMap { group in group.contacts.map(\.contactIdentifier) }).count
        let summary = ContactsScanSummary(
            duplicateGroupCount: groups.count,
            contactsReviewed: itemCount,
            recommendedMergeCount: groups.reduce(0) { $0 + max(0, $1.contacts.count - 1) },
            incompleteContactCount: groups.flatMap(\.contacts).filter { $0.phoneNumber == nil || $0.emailAddress == nil }.count,
            emptyContactCount: 0,
            cleanupActionCount: groups.reduce(0) { $0 + max(0, $1.contacts.count - 1) }
        )
        guard !groups.isEmpty else { return nil }
        return CleanerCluster(
            id: canonicalClusterID(for: cluster.kind, originalID: cluster.id),
            kind: cluster.kind,
            title: cluster.title,
            subtitle: "\(groups.count) duplicate contact groups found",
            itemCount: itemCount,
            reclaimableMB: 0,
            confidence: cluster.confidence,
            tiles: cluster.tiles,
            contactGroups: groups,
            contactsSummary: summary
        )
    }

    private static func validReviewClusters(from clusters: [CleanerCluster]) -> [CleanerCluster] {
        clusters.compactMap(validReviewCluster)
    }

    private static func validReviewCluster(_ cluster: CleanerCluster) -> CleanerCluster? {
        switch cluster.kind {
        case .duplicates, .similar:
            let validGroups = cluster.photoGroups.compactMap { group -> CleanerPhotoGroup? in
                let uniqueTiles = uniquePhotoTiles(group.tiles).filter { $0.assetIdentifier != nil }
                guard uniqueTiles.count >= 2 else { return nil }
                let keeperID = uniqueTiles.contains(where: { $0.id == group.recommendedKeeperID }) ? group.recommendedKeeperID : (uniqueTiles.first(where: \.isKeeper)?.id ?? uniqueTiles[0].id)
                return CleanerPhotoGroup(
                    id: group.id,
                    title: group.title,
                    subtitle: group.subtitle,
                    tiles: uniqueTiles,
                    recommendedKeeperID: keeperID,
                    reclaimableMB: uniqueTiles.filter { $0.id != keeperID && !$0.isFavorite }.reduce(0) { $0 + $1.estimatedSizeMB },
                    confidence: group.confidence
                )
            }
            guard !validGroups.isEmpty else { return nil }
            return photoCluster(cluster, groups: validGroups)
        case .selfies, .livePhotos, .bursts, .screenshots, .animated, .rawPhotos, .blurry:
            let validGroups = cluster.photoGroups.compactMap { group -> CleanerPhotoGroup? in
                let uniqueTiles = uniquePhotoTiles(group.tiles).filter { $0.assetIdentifier != nil }
                guard !uniqueTiles.isEmpty else { return nil }
                return CleanerPhotoGroup(
                    id: group.id,
                    title: group.title,
                    subtitle: group.subtitle,
                    tiles: uniqueTiles,
                    recommendedKeeperID: uniqueTiles.first(where: \.isKeeper)?.id ?? group.recommendedKeeperID,
                    reclaimableMB: uniqueTiles.filter { !$0.isFavorite }.reduce(0) { $0 + $1.estimatedSizeMB },
                    confidence: group.confidence
                )
            }
            guard !validGroups.isEmpty else { return nil }
            return photoCluster(cluster, groups: validGroups)
        case .videos, .screenRecordings, .proResVideos, .allVideos, .compressedVideos:
            let validGroups = cluster.videoGroups.compactMap { group -> VideoCleanupGroup? in
                var seen = Set<String>()
                let videos = group.videos.filter { video in
                    guard !video.assetIdentifier.isEmpty, !seen.contains(video.assetIdentifier) else { return false }
                    seen.insert(video.assetIdentifier)
                    return true
                }
                guard !videos.isEmpty else { return nil }
                return VideoCleanupGroup(id: group.id, title: group.title, subtitle: group.subtitle, videos: videos, suggestedAction: group.suggestedAction, confidence: group.confidence)
            }
            guard !validGroups.isEmpty else { return nil }
            return videoCluster(cluster, groups: validGroups)
        case .contacts:
            return cluster.contactGroups.isEmpty && cluster.itemCount == 0 ? nil : cluster
        }
    }

    private static func uniquePhotoTiles(_ tiles: [PhotoTile]) -> [PhotoTile] {
        var seen = Set<String>()
        var output: [PhotoTile] = []
        output.reserveCapacity(tiles.count)
        for tile in tiles {
            let key = tile.assetIdentifier ?? tile.id
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            output.append(tile)
        }
        return output
    }

    private static func photoCluster(_ cluster: CleanerCluster, groups: [CleanerPhotoGroup]) -> CleanerCluster {
        let itemCount = groups.reduce(0) { $0 + $1.tiles.count }
        let reclaimableMB = groups.reduce(0) { $0 + $1.reclaimableMB }
        return CleanerCluster(
            id: canonicalClusterID(for: cluster.kind, originalID: cluster.id),
            kind: cluster.kind,
            title: cluster.title,
            subtitle: cluster.subtitle,
            itemCount: itemCount,
            reclaimableMB: reclaimableMB,
            confidence: cluster.confidence,
            tiles: Array(groups.flatMap(\.tiles).prefix(5)),
            photoGroups: groups
        )
    }

    private static func videoCluster(_ cluster: CleanerCluster, groups: [VideoCleanupGroup]) -> CleanerCluster {
        let uniqueVideos = uniqueVideoItems(groups.flatMap(\.videos))
        let reviewableVideos = uniqueVideos.filter { !$0.isProtected && !$0.isRecommendedDeletion }
        let originalStorage = reviewableVideos.reduce(0) { $0 + $1.originalSizeMB }
        let afterCompression = reviewableVideos.reduce(0) { $0 + $1.balancedCompressedSizeMB }
        let savings = max(0, originalStorage - afterCompression)
        let summary = VideoScanSummary(
            videosScanned: uniqueVideos.count,
            largeVideosFound: uniqueVideos.count,
            selectedForCompressionCount: 0,
            selectedForDeletionCount: 0,
            originalStorageMB: originalStorage,
            estimatedStorageAfterCompressionMB: afterCompression,
            estimatedSavingsMB: savings,
            estimatedReductionPercent: originalStorage > 0 ? Double(savings) / Double(originalStorage) : 0
        )
        return CleanerCluster(
            id: canonicalClusterID(for: cluster.kind, originalID: cluster.id),
            kind: cluster.kind,
            title: cluster.title,
            subtitle: cluster.subtitle,
            itemCount: uniqueVideos.count,
            reclaimableMB: cluster.kind == .compressedVideos ? cluster.reclaimableMB : savings,
            confidence: cluster.confidence,
            tiles: Array(cluster.tiles.filter { tile in tile.assetIdentifier != nil }.prefix(5)),
            videoGroups: groups,
            videoSummary: summary
        )
    }

    private static func uniqueVideoItems(_ videos: [VideoCleanupItem]) -> [VideoCleanupItem] {
        var seen = Set<String>()
        var output: [VideoCleanupItem] = []
        output.reserveCapacity(videos.count)
        for video in videos where !seen.contains(video.assetIdentifier) {
            seen.insert(video.assetIdentifier)
            output.append(video)
        }
        return output
    }

    private static func deduplicatedReviewClusters(_ clusters: [CleanerCluster]) -> [CleanerCluster] {
        var seenCanonicalIDs: Set<String> = []
        var output: [CleanerCluster] = []
        for cluster in clusters {
            let canonicalID = canonicalClusterID(for: cluster.kind, originalID: cluster.id)
            guard !seenCanonicalIDs.contains(canonicalID) else { continue }
            seenCanonicalIDs.insert(canonicalID)
            if cluster.id == canonicalID {
                output.append(cluster)
            } else {
                output.append(
                    CleanerCluster(
                        id: canonicalID,
                        kind: cluster.kind,
                        title: cluster.title,
                        subtitle: cluster.subtitle,
                        itemCount: cluster.itemCount,
                        reclaimableMB: cluster.reclaimableMB,
                        confidence: cluster.confidence,
                        tiles: cluster.tiles,
                        photoGroups: cluster.photoGroups,
                        contactGroups: cluster.contactGroups,
                        contactsSummary: cluster.contactsSummary,
                        videoGroups: cluster.videoGroups,
                        videoSummary: cluster.videoSummary
                    )
                )
            }
        }
        return output
    }

    private static func canonicalClusterID(for kind: ClusterKind, originalID: String) -> String {
        switch kind {
        case .duplicates:
            return "exact_duplicates"
        case .similar:
            return "similar_shots"
        case .selfies:
            return "selfies_review"
        case .livePhotos:
            return "live_photos_review"
        case .screenRecordings:
            return "screen_recordings_review"
        case .bursts:
            return "bursts_review"
        case .screenshots:
            return "screenshot_pileup"
        case .animated:
            return "animated_review"
        case .rawPhotos:
            return "raw_photos_review"
        case .blurry:
            return "blurry_photos"
        case .videos:
            return "large_videos"
        case .proResVideos:
            return "prores_videos_review"
        case .allVideos:
            return "all_videos_review"
        case .compressedVideos:
            return "compressed_by_app"
        case .contacts:
            return "duplicate_contacts"
        }
    }

    func toggleProtectedMemory(_ id: String) {
        if protectedMemoryIDs.contains(id) {
            protectedMemoryIDs.remove(id)
        } else {
            protectedMemoryIDs.insert(id)
        }
        persistProtectedMemoryIDs()
        pulseSeed += 1
    }
}
