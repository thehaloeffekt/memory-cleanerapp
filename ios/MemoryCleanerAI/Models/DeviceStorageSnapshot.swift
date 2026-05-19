import Foundation
import UIKit

nonisolated struct DeviceStorageSnapshot: Hashable, Sendable {
    let deviceName: String
    let totalBytes: Int64?
    let usedBytes: Int64?
    let availableBytes: Int64?

    static let unavailable = DeviceStorageSnapshot(
        deviceName: "iPhone",
        totalBytes: nil,
        usedBytes: nil,
        availableBytes: nil
    )

    var usedFraction: Double? {
        guard let totalBytes, let usedBytes, totalBytes > 0 else { return nil }
        return min(1, max(0, Double(usedBytes) / Double(totalBytes)))
    }

    var freeFraction: Double? {
        guard let usedFraction else { return nil }
        return min(1, max(0, 1 - usedFraction))
    }

    var totalText: String {
        formatted(bytes: totalBytes)
    }

    var usedText: String {
        formatted(bytes: usedBytes)
    }

    var availableText: String {
        formatted(bytes: availableBytes)
    }

    var usedPercentText: String {
        formatted(percent: usedFraction)
    }

    var freePercentText: String {
        formatted(percent: freeFraction)
    }

    var storageHealthTitle: String {
        guard let usedFraction else { return "Not available" }
        switch usedFraction {
        case ...0.50:
            return "Excellent"
        case ...0.70:
            return "Good"
        case ...0.90:
            return "Needs Attention"
        default:
            return "Almost Full"
        }
    }

    var storageSummaryText: String {
        guard let usedFraction else { return "Storage details are not available on this device." }
        let percent = formatted(percent: usedFraction)
        return "Your storage is \(percent) full"
    }

    @MainActor
    static func current() -> DeviceStorageSnapshot {
        let capacities = storageCapacities()
        let normalized = normalizedStorage(totalBytes: capacities.totalBytes, availableBytes: capacities.availableBytes)
        return DeviceStorageSnapshot(
            deviceName: DeviceModelNameResolver.currentDeviceName(),
            totalBytes: normalized.totalBytes,
            usedBytes: normalized.usedBytes,
            availableBytes: normalized.availableBytes
        )
    }

    private func formatted(bytes: Int64?) -> String {
        guard let bytes, bytes > 0 else { return "Not available" }
        let formatter = ByteCountFormatter()
        formatter.countStyle = .decimal
        formatter.allowedUnits = [.useGB, .useMB]
        formatter.includesUnit = true
        formatter.includesCount = true
        formatter.isAdaptive = true
        return formatter.string(fromByteCount: bytes)
    }

    private func formatted(percent: Double?) -> String {
        guard let percent else { return "Not available" }
        return percent.formatted(.percent.precision(.fractionLength(0)))
    }

    @MainActor
    private static func storageCapacities() -> (totalBytes: Int64?, availableBytes: Int64?) {
        let homeURL = URL(fileURLWithPath: NSHomeDirectory())
        let resourceValues = try? homeURL.resourceValues(forKeys: [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ])

        let resourceTotal = resourceValues?.volumeTotalCapacity.flatMap { value in
            value > 0 ? Int64(value) : nil
        }
        let importantAvailable = resourceValues?.volumeAvailableCapacityForImportantUsage.flatMap { value in
            value > 0 ? value : nil
        }
        let standardAvailable = resourceValues?.volumeAvailableCapacity.flatMap { value in
            value > 0 ? Int64(value) : nil
        }

        if resourceTotal != nil || importantAvailable != nil || standardAvailable != nil {
            return (resourceTotal, importantAvailable ?? standardAvailable)
        }

        let attributes = try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory())
        let fileSystemTotal = (attributes?[.systemSize] as? NSNumber)?.int64Value
        let fileSystemFree = (attributes?[.systemFreeSize] as? NSNumber)?.int64Value
        return (
            (fileSystemTotal ?? 0) > 0 ? fileSystemTotal : nil,
            (fileSystemFree ?? 0) > 0 ? fileSystemFree : nil
        )
    }

    private static func normalizedStorage(totalBytes: Int64?, availableBytes: Int64?) -> (totalBytes: Int64?, usedBytes: Int64?, availableBytes: Int64?) {
        guard let totalBytes, totalBytes > 0 else {
            return (nil, nil, availableBytes)
        }

        guard let availableBytes, availableBytes >= 0 else {
            return (totalBytes, nil, nil)
        }

        let cappedAvailable = min(availableBytes, totalBytes)
        return (totalBytes, max(0, totalBytes - cappedAvailable), cappedAvailable)
    }
}

nonisolated private enum DeviceModelNameResolver {
    @MainActor
    static func currentDeviceName() -> String {
        let identifier = hardwareIdentifier()
        if let marketingName = marketingNames[identifier] {
            return marketingName
        }

        if identifier.contains("Simulator") || identifier == "x86_64" || identifier == "arm64" {
            return UIDevice.current.userInterfaceIdiom == .pad ? "iPad Simulator" : "iPhone Simulator"
        }

        if identifier.hasPrefix("iPhone") { return "iPhone" }
        if identifier.hasPrefix("iPad") { return "iPad" }
        return UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
    }

    private static func hardwareIdentifier() -> String {
        var systemInfo = utsname()
        uname(&systemInfo)
        let mirror = Mirror(reflecting: systemInfo.machine)
        let identifier = mirror.children.reduce(into: "") { partialResult, element in
            guard let value = element.value as? Int8, value != 0 else { return }
            partialResult.append(String(UnicodeScalar(UInt8(value))))
        }
        return identifier
    }

    private static let marketingNames: [String: String] = [
        "iPhone10,1": "iPhone 8",
        "iPhone10,2": "iPhone 8 Plus",
        "iPhone10,3": "iPhone X",
        "iPhone10,4": "iPhone 8",
        "iPhone10,5": "iPhone 8 Plus",
        "iPhone10,6": "iPhone X",
        "iPhone11,2": "iPhone XS",
        "iPhone11,4": "iPhone XS Max",
        "iPhone11,6": "iPhone XS Max",
        "iPhone11,8": "iPhone XR",
        "iPhone12,1": "iPhone 11",
        "iPhone12,3": "iPhone 11 Pro",
        "iPhone12,5": "iPhone 11 Pro Max",
        "iPhone12,8": "iPhone SE (2nd generation)",
        "iPhone13,1": "iPhone 12 mini",
        "iPhone13,2": "iPhone 12",
        "iPhone13,3": "iPhone 12 Pro",
        "iPhone13,4": "iPhone 12 Pro Max",
        "iPhone14,2": "iPhone 13 Pro",
        "iPhone14,3": "iPhone 13 Pro Max",
        "iPhone14,4": "iPhone 13 mini",
        "iPhone14,5": "iPhone 13",
        "iPhone14,6": "iPhone SE (3rd generation)",
        "iPhone14,7": "iPhone 14",
        "iPhone14,8": "iPhone 14 Plus",
        "iPhone15,2": "iPhone 14 Pro",
        "iPhone15,3": "iPhone 14 Pro Max",
        "iPhone15,4": "iPhone 15",
        "iPhone15,5": "iPhone 15 Plus",
        "iPhone16,1": "iPhone 15 Pro",
        "iPhone16,2": "iPhone 15 Pro Max",
        "iPhone17,1": "iPhone 16 Pro",
        "iPhone17,2": "iPhone 16 Pro Max",
        "iPhone17,3": "iPhone 16",
        "iPhone17,4": "iPhone 16 Plus",
        "iPhone17,5": "iPhone 16e",
        "iPad13,1": "iPad Air (4th generation)",
        "iPad13,2": "iPad Air (4th generation)",
        "iPad13,4": "iPad Pro 11-inch (3rd generation)",
        "iPad13,5": "iPad Pro 11-inch (3rd generation)",
        "iPad13,8": "iPad Pro 12.9-inch (5th generation)",
        "iPad13,9": "iPad Pro 12.9-inch (5th generation)",
        "iPad13,16": "iPad Air (5th generation)",
        "iPad13,17": "iPad Air (5th generation)",
        "iPad14,3": "iPad Pro 11-inch (4th generation)",
        "iPad14,4": "iPad Pro 11-inch (4th generation)",
        "iPad14,5": "iPad Pro 12.9-inch (6th generation)",
        "iPad14,6": "iPad Pro 12.9-inch (6th generation)",
        "iPad14,8": "iPad Air 11-inch (M2)",
        "iPad14,9": "iPad Air 11-inch (M2)",
        "iPad14,10": "iPad Air 13-inch (M2)",
        "iPad14,11": "iPad Air 13-inch (M2)",
        "iPad16,3": "iPad Pro 11-inch (M4)",
        "iPad16,4": "iPad Pro 11-inch (M4)",
        "iPad16,5": "iPad Pro 13-inch (M4)",
        "iPad16,6": "iPad Pro 13-inch (M4)"
    ]
}
