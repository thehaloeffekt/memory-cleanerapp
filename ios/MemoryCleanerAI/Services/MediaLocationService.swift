import Foundation
import CoreLocation

nonisolated struct MediaLocationCoordinate: Hashable, Sendable {
    let latitude: Double
    let longitude: Double

    var cacheKey: String {
        String(format: "%.4f,%.4f", latitude, longitude)
    }

    var rawCoordinatesText: String {
        String(format: "%.4f, %.4f", latitude, longitude)
    }
}

nonisolated struct ReadableMediaLocation: Codable, Hashable, Sendable {
    let city: String?
    let region: String?
    let country: String?
    let neighborhood: String?
    let landmark: String?
    let displayName: String
    let shortName: String
    let sortKey: String
    let rawCoordinatesText: String

    static func unknown(for coordinate: MediaLocationCoordinate) -> ReadableMediaLocation {
        ReadableMediaLocation(
            city: nil,
            region: nil,
            country: nil,
            neighborhood: nil,
            landmark: nil,
            displayName: "Unknown location",
            shortName: "Unknown location",
            sortKey: "~Unknown location",
            rawCoordinatesText: coordinate.rawCoordinatesText
        )
    }
}

@MainActor
enum MediaLocationService {
    private static let diskCacheKey = "mediaLocationCache.v1"
    private static var cachedLocations: [String: ReadableMediaLocation] = loadDiskCache()
    private static var inFlightRequests: [String: Task<ReadableMediaLocation, Never>] = [:]

    static func coordinate(latitude: Double?, longitude: Double?) -> MediaLocationCoordinate? {
        guard let latitude, let longitude else { return nil }
        guard latitude.isFinite, longitude.isFinite else { return nil }
        guard (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
        return MediaLocationCoordinate(latitude: latitude, longitude: longitude)
    }

    static func cachedLocation(latitude: Double?, longitude: Double?) -> ReadableMediaLocation? {
        guard let coordinate = coordinate(latitude: latitude, longitude: longitude) else { return nil }
        return cachedLocations[coordinate.cacheKey]
    }

    static func rawCoordinatesText(latitude: Double?, longitude: Double?) -> String? {
        coordinate(latitude: latitude, longitude: longitude)?.rawCoordinatesText
    }

    static func resolveLocation(latitude: Double?, longitude: Double?) async -> ReadableMediaLocation? {
        guard let coordinate = coordinate(latitude: latitude, longitude: longitude) else { return nil }
        if let cached = cachedLocations[coordinate.cacheKey] { return cached }
        if let request = inFlightRequests[coordinate.cacheKey] { return await request.value }

        let request = Task { @MainActor in
            await reverseGeocode(coordinate)
        }
        inFlightRequests[coordinate.cacheKey] = request
        let resolvedLocation = await request.value
        cachedLocations[coordinate.cacheKey] = resolvedLocation
        inFlightRequests[coordinate.cacheKey] = nil
        saveDiskCache()
        return resolvedLocation
    }

    private static func reverseGeocode(_ coordinate: MediaLocationCoordinate) async -> ReadableMediaLocation {
        do {
            let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
            let placemarks = try await CLGeocoder().reverseGeocodeLocation(location, preferredLocale: .current)
            guard let placemark = placemarks.first else { return .unknown(for: coordinate) }
            return makeReadableLocation(from: placemark, coordinate: coordinate)
        } catch {
            return .unknown(for: coordinate)
        }
    }

    private static func makeReadableLocation(from placemark: CLPlacemark, coordinate: MediaLocationCoordinate) -> ReadableMediaLocation {
        let country = cleaned(placemark.country)
        let region = normalizedRegion(cleaned(placemark.administrativeArea), countryCode: placemark.isoCountryCode, country: country)
        let city = cleaned(placemark.locality) ?? cleaned(placemark.subAdministrativeArea)
        let neighborhood = cleaned(placemark.subLocality)
        let landmark = landmarkName(from: placemark, excluding: [neighborhood, city, region, country])

        let fullComponents = uniqueComponents([landmark, neighborhood, city, region, country])
        let fallbackComponents = uniqueComponents([city, region, country])
        let displayName = (fullComponents.isEmpty ? fallbackComponents : fullComponents).joined(separator: ", ")
        let finalDisplayName = displayName.isEmpty ? "Unknown location" : displayName

        let shortRegion = shortRegionName(region, countryCode: placemark.isoCountryCode, country: country)
        let shortComponents = uniqueComponents([city ?? neighborhood, shortRegion ?? country])
        let shortName = shortComponents.isEmpty ? finalDisplayName : shortComponents.joined(separator: ", ")
        let sortKey = uniqueComponents([country, region, city ?? neighborhood, landmark]).joined(separator: "|")

        return ReadableMediaLocation(
            city: city,
            region: region,
            country: country,
            neighborhood: neighborhood,
            landmark: landmark,
            displayName: finalDisplayName,
            shortName: shortName,
            sortKey: sortKey.isEmpty ? "~Unknown location" : sortKey,
            rawCoordinatesText: coordinate.rawCoordinatesText
        )
    }

    private static func landmarkName(from placemark: CLPlacemark, excluding excludedValues: [String?]) -> String? {
        let excluded = Set(excludedValues.compactMap { cleaned($0)?.lowercased() })
        let candidates: [String?] = [
            placemark.areasOfInterest?.first,
            placemark.inlandWater,
            placemark.ocean
        ]

        for candidate in candidates {
            guard let value = cleaned(candidate) else { continue }
            guard !excluded.contains(value.lowercased()) else { continue }
            return value
        }
        return nil
    }

    private static func cleaned(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }

    private static func uniqueComponents(_ components: [String?]) -> [String] {
        var seen = Set<String>()
        var output: [String] = []
        for component in components.compactMap(cleaned) {
            let key = component.lowercased()
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            output.append(component)
        }
        return output
    }

    private static func normalizedRegion(_ region: String?, countryCode: String?, country: String?) -> String? {
        guard let region else { return nil }
        if countryCode == "US" || country == "United States" {
            return usStateNames[region.uppercased()] ?? region
        }
        return region
    }

    private static func shortRegionName(_ region: String?, countryCode: String?, country: String?) -> String? {
        guard let region else { return nil }
        if countryCode == "US" || country == "United States" {
            return usStateAbbreviations[region] ?? usStateAbbreviationsByUppercaseName[region.uppercased()] ?? region
        }
        return region
    }

    private static func loadDiskCache() -> [String: ReadableMediaLocation] {
        guard let data = UserDefaults.standard.data(forKey: diskCacheKey) else { return [:] }
        return (try? JSONDecoder().decode([String: ReadableMediaLocation].self, from: data)) ?? [:]
    }

    private static func saveDiskCache() {
        let trimmedCache = Dictionary(uniqueKeysWithValues: cachedLocations.sorted { lhs, rhs in
            lhs.key < rhs.key
        }.suffix(800))
        cachedLocations = trimmedCache
        guard let data = try? JSONEncoder().encode(trimmedCache) else { return }
        UserDefaults.standard.set(data, forKey: diskCacheKey)
    }

    private static let usStateNames: [String: String] = [
        "AL": "Alabama", "AK": "Alaska", "AZ": "Arizona", "AR": "Arkansas", "CA": "California",
        "CO": "Colorado", "CT": "Connecticut", "DE": "Delaware", "FL": "Florida", "GA": "Georgia",
        "HI": "Hawaii", "ID": "Idaho", "IL": "Illinois", "IN": "Indiana", "IA": "Iowa",
        "KS": "Kansas", "KY": "Kentucky", "LA": "Louisiana", "ME": "Maine", "MD": "Maryland",
        "MA": "Massachusetts", "MI": "Michigan", "MN": "Minnesota", "MS": "Mississippi", "MO": "Missouri",
        "MT": "Montana", "NE": "Nebraska", "NV": "Nevada", "NH": "New Hampshire", "NJ": "New Jersey",
        "NM": "New Mexico", "NY": "New York", "NC": "North Carolina", "ND": "North Dakota", "OH": "Ohio",
        "OK": "Oklahoma", "OR": "Oregon", "PA": "Pennsylvania", "RI": "Rhode Island", "SC": "South Carolina",
        "SD": "South Dakota", "TN": "Tennessee", "TX": "Texas", "UT": "Utah", "VT": "Vermont",
        "VA": "Virginia", "WA": "Washington", "WV": "West Virginia", "WI": "Wisconsin", "WY": "Wyoming",
        "DC": "District of Columbia"
    ]

    private static let usStateAbbreviations: [String: String] = Dictionary(uniqueKeysWithValues: usStateNames.map { ($0.value, $0.key) })
    private static let usStateAbbreviationsByUppercaseName: [String: String] = Dictionary(uniqueKeysWithValues: usStateNames.map { ($0.value.uppercased(), $0.key) })
}
