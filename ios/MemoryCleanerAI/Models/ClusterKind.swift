import Foundation

nonisolated enum ClusterKind: String, Sendable, Hashable {
    case duplicates
    case similar
    case screenshots
    case blurry
    case videos
    case compressedVideos
    case contacts
}
