import Foundation
import Observation

@Observable
@MainActor
final class CleanerViewModel {
    var selectedTab: CleanerTab = .clean
    var phase: CleanerPhase = .idle
    var access: PhotoLibraryAccess = PhotoLibraryService.currentAccess()
    var contactAccess: ContactAccess = ContactCleanupService.currentAccess()
    var snapshot: PhotoLibrarySnapshot = .demo
    var scanProgress: Double = 0
    var scanStageText: String = PhotoScanStage.readingLibrary.rawValue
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

    var clusters: [CleanerCluster] = CleanerCluster.samples
    let insights: [StorageInsight] = StorageInsight.samples

    var isScanning: Bool {
        phase == .scanning || phase == .requestingAccess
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

    var reviewedCount: Int {
        reviewedClusterIDs.count
    }

    var storageUsageProgress: Double {
        min(0.94, Double(snapshot.estimatedStorageInMB) / 90000)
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

    func selectTab(_ tab: CleanerTab) {
        guard selectedTab != tab else { return }
        selectedTab = tab
    }

    func refreshAccess() {
        access = PhotoLibraryService.currentAccess()
        contactAccess = ContactCleanupService.currentAccess()
    }

    func prepareForLaunch() async {
        refreshAccess()
        guard access.canRead else { return }

        snapshot = await PhotoLibraryService.makeSnapshotAsync()
        var launchClusters = await PhotoLibraryService.makeLiveClustersAsync(from: CleanerCluster.samples)
        let contactCluster = ContactCleanupService.makeCluster(from: ContactScanResult(summary: .empty, groups: []), access: contactAccess)
        if !launchClusters.contains(where: { $0.kind == .contacts }) {
            launchClusters.append(contactCluster)
        }
        clusters = launchClusters
        PhotoLibraryService.preheatThumbnails(for: clusters)
        phase = .ready
    }

    func startSmartScan() async {
        guard !isScanning else { return }
        phase = .requestingAccess
        scanProgress = 0
        scanStageText = PhotoScanStage.readingLibrary.rawValue
        scannedPhotoCount = 0
        totalPhotoScanCount = 0
        scannedContactCount = 0
        totalContactScanCount = 0
        scannedVideoCount = 0
        totalVideoScanCount = 0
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

        guard access.canRead || contactAccess.canRead else {
            phase = .idle
            scanProgress = 0
            return
        }

        phase = .scanning
        scanProgress = 0.04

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

        let videoCluster = VideoLibraryService.makeCluster(from: videoResult, access: access)
        let contactCluster = ContactCleanupService.makeCluster(from: contactResult, access: contactAccess)
        snapshot = photoResult.snapshot
        clusters = photoResult.clusters.filter { $0.kind != .contacts && $0.kind != .videos } + [videoCluster, contactCluster]
        reviewedClusterIDs.removeAll()
        selectedPhotoIDsByCluster.removeAll()
        selectedContactIDsByCluster.removeAll()
        selectedVideoIDsByCluster.removeAll()
        reviewPath.removeAll()
        PhotoLibraryService.preheatThumbnails(for: clusters)
        scanProgress = 1
        phase = .ready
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

    func restoreDemo() {
        reviewedClusterIDs.removeAll()
        selectedPhotoIDsByCluster.removeAll()
        selectedContactIDsByCluster.removeAll()
        selectedVideoIDsByCluster.removeAll()
        reviewPath.removeAll()
        clusters = CleanerCluster.samples
        cleanedMB = 0
        removedItems = 0
        phase = .ready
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

    func toggleProtectedMemory(_ id: String) {
        if protectedMemoryIDs.contains(id) {
            protectedMemoryIDs.remove(id)
        } else {
            protectedMemoryIDs.insert(id)
        }
        pulseSeed += 1
    }
}
