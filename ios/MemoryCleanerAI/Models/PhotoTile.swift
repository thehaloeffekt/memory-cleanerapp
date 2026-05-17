import Foundation

nonisolated struct PhotoTile: Identifiable, Hashable, Sendable {
    let id: String
    let symbolName: String
    let qualityScore: Int
    let isKeeper: Bool
}
