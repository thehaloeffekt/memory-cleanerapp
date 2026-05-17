import Foundation

nonisolated enum PhotoLibraryAccess: String, Sendable {
    case notDetermined
    case limited
    case authorized
    case denied
    case restricted
    case unknown

    var canRead: Bool {
        self == .authorized || self == .limited
    }

    var displayTitle: String {
        switch self {
        case .notDetermined:
            "Permission needed"
        case .limited:
            "Limited access"
        case .authorized:
            "Library connected"
        case .denied:
            "Access denied"
        case .restricted:
            "Access restricted"
        case .unknown:
            "Access unknown"
        }
    }

    var displayMessage: String {
        switch self {
        case .notDetermined:
            "Allow photo access to scan duplicates and screenshots."
        case .limited:
            "Scanning the photos you selected. Full access improves results."
        case .authorized:
            "Ready for private on-device cleanup analysis."
        case .denied:
            "Open Settings to allow Memory Cleaner AI to review your library."
        case .restricted:
            "Photo access is restricted on this device."
        case .unknown:
            "We could not read the current photo access state."
        }
    }
}
