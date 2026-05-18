import Foundation

nonisolated enum ContactAccess: String, Sendable, Hashable {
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
            "Contacts access needed"
        case .limited:
            "Limited contacts access"
        case .authorized:
            "Contacts connected"
        case .denied:
            "Contacts access denied"
        case .restricted:
            "Contacts access restricted"
        case .unknown:
            "Contacts access unknown"
        }
    }

    var displayMessage: String {
        switch self {
        case .notDetermined:
            "Allow contacts access to scan duplicate, incomplete, and empty contact cards."
        case .limited:
            "Scanning the contacts you allowed. Full access improves cleanup results."
        case .authorized:
            "Ready to scan your full contacts list on device."
        case .denied:
            "Open Settings to allow Memory Cleaner AI to review duplicate and incomplete contacts."
        case .restricted:
            "Contacts access is restricted on this device."
        case .unknown:
            "We could not read the current contacts access state."
        }
    }
}
