import Foundation

nonisolated enum MonetizationFeatureFlags {
    static let ENABLE_MONETIZATION: Bool = boolValue(for: "ENABLE_MONETIZATION", defaultValue: true)
    static let ENABLE_ADMOB_TEST_ADS: Bool = boolValue(for: "ENABLE_ADMOB_TEST_ADS", defaultValue: true)
    static let ENABLE_LIVE_ADS: Bool = boolValue(for: "ENABLE_LIVE_ADS", defaultValue: false)
    static let ENABLE_APPLE_IAP_TESTING: Bool = boolValue(for: "ENABLE_APPLE_IAP_TESTING", defaultValue: true)

    static let testAdMobAppID: String = "ca-app-pub-3940256099942544~1458002511"
    static let testAnchoredBannerAdUnitID: String = "ca-app-pub-3940256099942544/2435281174"
    static let liveAnchoredBannerAdUnitID: String = ""

    static var canRequestAds: Bool {
        ENABLE_MONETIZATION && (ENABLE_ADMOB_TEST_ADS || (ENABLE_LIVE_ADS && !liveAnchoredBannerAdUnitID.isEmpty))
    }

    static var bannerAdUnitID: String? {
        if ENABLE_LIVE_ADS, !liveAnchoredBannerAdUnitID.isEmpty {
            return liveAnchoredBannerAdUnitID
        }

        if ENABLE_ADMOB_TEST_ADS {
            return testAnchoredBannerAdUnitID
        }

        return nil
    }

    private static func boolValue(for key: String, defaultValue: Bool) -> Bool {
        guard let rawValue = Bundle.main.object(forInfoDictionaryKey: key) else {
            return defaultValue
        }

        if let boolValue = rawValue as? Bool {
            return boolValue
        }

        if let stringValue = rawValue as? String {
            let normalized = stringValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if ["true", "yes", "1", "enabled"].contains(normalized) { return true }
            if ["false", "no", "0", "disabled"].contains(normalized) { return false }
        }

        return defaultValue
    }
}
