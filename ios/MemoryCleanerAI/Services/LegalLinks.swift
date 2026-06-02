import Foundation

/// Single source of truth for the app's legal and support URLs.
/// Used by PaywallView (App Store Guideline 3.1.2 disclosure) and ProfileSettingsView.
nonisolated enum LegalLinks {
    static let privacyPolicy = URL(string: "https://saltersoftwaresolutions.com/apps/memory-cleaner-ai/privacy")!
    static let termsOfUse = URL(string: "https://saltersoftwaresolutions.com/apps/memory-cleaner-ai/terms")!
    static let support = URL(string: "https://saltersoftwaresolutions.com/apps/memory-cleaner-ai/support")!
}
