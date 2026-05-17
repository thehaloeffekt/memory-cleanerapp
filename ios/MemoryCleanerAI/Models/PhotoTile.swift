import Foundation

nonisolated struct PhotoTile: Identifiable, Hashable, Sendable {
    let id: String
    let symbolName: String
    let qualityScore: Int
    let isKeeper: Bool
    let assetIdentifier: String?

    init(
        id: String,
        symbolName: String,
        qualityScore: Int,
        isKeeper: Bool,
        assetIdentifier: String? = nil
    ) {
        self.id = id
        self.symbolName = symbolName
        self.qualityScore = qualityScore
        self.isKeeper = isKeeper
        self.assetIdentifier = assetIdentifier
    }
}
