import Foundation

nonisolated enum ClusterKind: String, Sendable, Hashable {
    case duplicates
    case similar
    case selfies
    case livePhotos
    case screenRecordings
    case bursts
    case screenshots
    case animated
    case rawPhotos
    case blurry
    case videos
    case proResVideos
    case allVideos
    case compressedVideos
    case contacts

    var isManualPhotoReview: Bool {
        switch self {
        case .selfies, .livePhotos, .bursts, .screenshots, .animated, .rawPhotos:
            true
        default:
            false
        }
    }

    var isPhotoReview: Bool {
        switch self {
        case .duplicates, .similar, .selfies, .livePhotos, .bursts, .screenshots, .animated, .rawPhotos, .blurry:
            true
        default:
            false
        }
    }

    var isVideoReview: Bool {
        switch self {
        case .videos, .screenRecordings, .proResVideos, .allVideos, .compressedVideos:
            true
        default:
            false
        }
    }
}
