import Foundation
import RevenueCat

/// Configures RevenueCat once at app launch for remove-ads purchases.
enum RevenueCatConfigurationService {
    static func configure() {
        let apiKey = MonetizationConfig.revenueCatAPIKey
        guard !apiKey.isEmpty else {
            #if DEBUG
            print("RevenueCat API key is missing. Purchases will be unavailable.")
            #endif
            return
        }

        #if DEBUG
        Purchases.logLevel = .debug
        #endif
        Purchases.configure(withAPIKey: apiKey)
    }
}
