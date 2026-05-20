import Foundation

/// Central product, ad, and privacy identifiers for Memory Cleaner AI monetization.
nonisolated enum MonetizationConfig {
    static let revenueCatAPIKey = "appl_KvKMGieemFpgWBZCAmmBhjtKavP"
    static let entitlementIdentifier = "ad_free"
    static let offeringIdentifier = "default"
    static let monthlyProductIdentifier = "memory_cleaner_ai_remove_ads_monthly"
    static let lifetimeProductIdentifier = "memory_cleaner_ai_remove_ads_lifetime"

    static let adSystemEnabled = true
    static let useTestAds = true
    static let adLoadDelaySeconds: TimeInterval = 4

    static let placeholderAdMobIOSAppIdentifier = "PLACEHOLDER_ADMOB_IOS_APP_ID"
    static let placeholderBannerAdUnitIdentifier = "PLACEHOLDER_ADMOB_BANNER_ID"
    static let placeholderNativeAdUnitIdentifier = "PLACEHOLDER_ADMOB_NATIVE_ID"

    static let googleTestAdMobIOSAppIdentifier = "ca-app-pub-3940256099942544~1458002511"
    static let googleTestBannerAdUnitIdentifier = "ca-app-pub-3940256099942544/2934735716"
    static let googleTestNativeAdUnitIdentifier = "ca-app-pub-3940256099942544/3986624511"

    static var activeBannerAdUnitIdentifier: String {
        if useTestAds { return googleTestBannerAdUnitIdentifier }
        return isValidAdUnitIdentifier(placeholderBannerAdUnitIdentifier) ? placeholderBannerAdUnitIdentifier : ""
    }

    static var hasValidBannerAdUnitIdentifier: Bool {
        isValidAdUnitIdentifier(activeBannerAdUnitIdentifier)
    }

    static func isValidAdUnitIdentifier(_ identifier: String) -> Bool {
        let trimmedIdentifier = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedIdentifier.hasPrefix("ca-app-pub-") && trimmedIdentifier.contains("/") && !trimmedIdentifier.localizedCaseInsensitiveContains("placeholder")
    }

    static let privacyPolicyURL = URL(string: "https://saltersoftwaresolutions.com/apps/memory-cleaner-ai/privacy")
    static let termsOfUseURL = URL(string: "https://saltersoftwaresolutions.com/apps/memory-cleaner-ai/terms")
    static let supportURL = URL(string: "https://saltersoftwaresolutions.com/apps/memory-cleaner-ai/support")
    static let doNotSellURL = URL(string: "https://saltersoftwaresolutions.com/apps/memory-cleaner-ai/privacy#do-not-sell")
    static let subscriptionManagementURL = URL(string: "https://apps.apple.com/account/subscriptions")
}
