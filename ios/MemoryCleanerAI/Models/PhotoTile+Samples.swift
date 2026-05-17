import Foundation

nonisolated extension PhotoTile {
    static func makeSet(prefix: String, symbols: [String], keeperIndex: Int) -> [PhotoTile] {
        symbols.enumerated().map { index, symbol in
            PhotoTile(
                id: "\(prefix)-\(index)",
                symbolName: symbol,
                qualityScore: max(42, 96 - (abs(index - keeperIndex) * 9) - index),
                isKeeper: index == keeperIndex
            )
        }
    }
}
