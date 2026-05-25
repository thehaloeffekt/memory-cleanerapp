import Foundation

nonisolated struct StorageInsight: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let value: String
    let caption: String
    let symbolName: String
    let progress: Double
}
