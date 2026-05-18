import Foundation

nonisolated struct PhotoTile: Identifiable, Hashable, Sendable {
    let id: String
    let symbolName: String
    let qualityScore: Int
    let isKeeper: Bool
    let assetIdentifier: String?
    let estimatedSizeMB: Int
    let isFavorite: Bool
    let isScreenshot: Bool
    let isEdited: Bool
    let isLowerQuality: Bool
    let primaryBadge: String?
    let confidenceLabel: String?
    let creationTime: TimeInterval
    let hasLocation: Bool
    let locationLatitude: Double?
    let locationLongitude: Double?

    init(
        id: String,
        symbolName: String,
        qualityScore: Int,
        isKeeper: Bool,
        assetIdentifier: String? = nil,
        estimatedSizeMB: Int = 0,
        isFavorite: Bool = false,
        isScreenshot: Bool = false,
        isEdited: Bool = false,
        isLowerQuality: Bool = false,
        primaryBadge: String? = nil,
        confidenceLabel: String? = nil,
        creationTime: TimeInterval = 0,
        hasLocation: Bool = false,
        locationLatitude: Double? = nil,
        locationLongitude: Double? = nil
    ) {
        self.id = id
        self.symbolName = symbolName
        self.qualityScore = qualityScore
        self.isKeeper = isKeeper
        self.assetIdentifier = assetIdentifier
        self.estimatedSizeMB = estimatedSizeMB
        self.isFavorite = isFavorite
        self.isScreenshot = isScreenshot
        self.isEdited = isEdited
        self.isLowerQuality = isLowerQuality
        self.primaryBadge = primaryBadge
        self.confidenceLabel = confidenceLabel
        self.creationTime = creationTime
        self.hasLocation = hasLocation
        self.locationLatitude = locationLatitude
        self.locationLongitude = locationLongitude
    }
}
