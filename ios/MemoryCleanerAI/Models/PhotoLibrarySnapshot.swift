import Foundation

nonisolated struct PhotoLibrarySnapshot: Sendable {
    let imageCount: Int
    let screenshotCount: Int
    let estimatedStorageInMB: Int

    static let demo = PhotoLibrarySnapshot(
        imageCount: 18462,
        screenshotCount: 1294,
        estimatedStorageInMB: 64280
    )
}
