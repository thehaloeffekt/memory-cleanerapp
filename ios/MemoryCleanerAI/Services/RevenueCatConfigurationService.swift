import Foundation
import RevenueCat

/// Configures RevenueCat once at app launch for remove-ads purchases.
enum RevenueCatConfigurationService {
    static var isConfigured: Bool {
        Purchases.isConfigured
    }

    static func configure() {
        guard !Purchases.isConfigured else { return }

        let apiKey = MonetizationConfig.revenueCatAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !apiKey.isEmpty, !apiKey.localizedCaseInsensitiveContains("placeholder") else {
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
