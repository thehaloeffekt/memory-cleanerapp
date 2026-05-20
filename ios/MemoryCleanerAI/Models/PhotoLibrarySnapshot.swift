import Foundation

nonisolated struct PhotoLibrarySnapshot: Sendable {
    let imageCount: Int
    let screenshotCount: Int
    let estimatedStorageInMB: Int

    static let empty = PhotoLibrarySnapshot(
        imageCount: 0,
        screenshotCount: 0,
        estimatedStorageInMB: 0
    )

    static let demo = PhotoLibrarySnapshot(
        imageCount: 18462,
        screenshotCount: 1294,
        estimatedStorageInMB: 64280
    )
}
