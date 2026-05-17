import Foundation

nonisolated struct StorageInsight: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let value: String
    let caption: String
    let symbolName: String
    let progress: Double

    static let samples: [StorageInsight] = [
        StorageInsight(id: "camera-roll", title: "Camera Roll", value: "64.3 GB", caption: "Photos and videos", symbolName: "photo.stack.fill", progress: 0.72),
        StorageInsight(id: "screenshots", title: "Screenshots", value: "1.7 GB", caption: "Mostly older than 90 days", symbolName: "iphone.gen3", progress: 0.36),
        StorageInsight(id: "whatsapp", title: "Shared Media", value: "8.8 GB", caption: "Saved duplicates from apps", symbolName: "bubble.left.and.bubble.right.fill", progress: 0.58),
        StorageInsight(id: "recent", title: "Recent Growth", value: "+4.2 GB", caption: "Added in the last 30 days", symbolName: "chart.line.uptrend.xyaxis", progress: 0.44)
    ]
}
