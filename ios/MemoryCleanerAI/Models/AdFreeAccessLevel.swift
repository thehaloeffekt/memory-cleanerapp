import Foundation

nonisolated enum AdFreeAccessLevel: String, Sendable {
    case free
    case monthly
    case lifetime
    case unknownPremium

    var title: String {
        switch self {
        case .free:
            "Free with ads"
        case .monthly:
            "Ad-Free Monthly"
        case .lifetime:
            "Ad-Free Lifetime"
        case .unknownPremium:
            "Ad-Free Active"
        }
    }

    var statusMessage: String {
        switch self {
        case .free:
            "Upgrade anytime to remove ads everywhere."
        case .monthly:
            "Your monthly ad-free subscription is active."
        case .lifetime:
            "Your lifetime ad-free unlock is active forever."
        case .unknownPremium:
            "Your ad-free entitlement is active."
        }
    }

    var isPremium: Bool {
        self != .free
    }
}
