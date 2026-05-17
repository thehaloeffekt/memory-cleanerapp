import Foundation

nonisolated enum CleanerPhase: String, Sendable {
    case idle
    case requestingAccess
    case scanning
    case ready
    case cleaned
}
