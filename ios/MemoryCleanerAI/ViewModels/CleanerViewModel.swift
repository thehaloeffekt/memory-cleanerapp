import Foundation
import Observation

@Observable
@MainActor
final class CleanerViewModel {
    var selectedTab: CleanerTab = .clean
    var phase: CleanerPhase = .idle
    var access: PhotoLibraryAccess = PhotoLibraryService.currentAccess()
    var snapshot: PhotoLibrarySnapshot = .demo
    var scanProgress: Double = 0
    var selectedCluster: CleanerCluster?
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

    func selectTab(_ tab: CleanerTab) {
        guard selectedTab != tab else { return }
        selectedTab = tab
    }

    func refreshAccess() {
        access = PhotoLibraryService.currentAccess()
    }

    func startSmartScan() async {
        guard !isScanning else { return }
        phase = .requestingAccess
        scanProgress = 0
        pulseSeed += 1

        if access == .notDetermined {
            access = await PhotoLibraryService.requestAccess()
        } else {
            access = PhotoLibraryService.currentAccess()
        }

        guard access.canRead else {
            phase = .idle
            scanProgress = 0
            return
        }

        phase = .scanning
        scanProgress = 0.08
        async let refreshedSnapshot = PhotoLibraryService.makeSnapshotAsync()
        async let refreshedClusters = PhotoLibraryService.makeLiveClustersAsync(from: CleanerCluster.samples)

        for step in 1...12 {
            try? await Task.sleep(for: .milliseconds(95))
            scanProgress = Double(step) / 12
        }

        snapshot = await refreshedSnapshot
        clusters = await refreshedClusters
        PhotoLibraryService.preheatThumbnails(for: clusters)
        scanProgress = 1
        phase = .ready
        pulseSeed += 1
    }

    func openReview(_ cluster: CleanerCluster) {
        selectedCluster = cluster
    }

    func completeReview(for cluster: CleanerCluster) {
        reviewedClusterIDs.insert(cluster.id)
        cleanedMB += cluster.reclaimableMB
        removedItems += max(0, cluster.itemCount - 1)
        selectedCluster = nil
        phase = reviewedClusterIDs.count == clusters.count ? .cleaned : .ready
        pulseSeed += 1
    }

    func restoreDemo() {
        reviewedClusterIDs.removeAll()
        clusters = CleanerCluster.samples
        cleanedMB = 0
        removedItems = 0
        phase = .ready
        scanProgress = 1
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
