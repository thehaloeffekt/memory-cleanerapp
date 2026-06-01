import Foundation

/// Single source of truth for in-app purchase product identifiers.
/// Referenced by PurchaseManager and the local StoreKit configuration.
nonisolated enum StoreProducts {
    /// Auto-renewing monthly subscription, $1.99/mo, with a 7-day free trial introductory offer.
    static let monthly = "com.saltersoftwaresolutions.memorycleanerai.premium.monthly"

    /// Non-consumable lifetime unlock, $9.99 one-time.
    static let lifetime = "com.saltersoftwaresolutions.memorycleanerai.premium.lifetime"

    /// All product identifiers to load from the App Store.
    static let all: [String] = [monthly, lifetime]
}
