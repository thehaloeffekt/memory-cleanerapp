import Foundation
import Observation
import StoreKit

nonisolated enum StoreKitAdFreeProductID: String, CaseIterable, Sendable {
    case removeAdsForever = "remove_ads_forever"
    case adFreeMonthly = "ad_free_monthly"
}

nonisolated enum AdFreeEntitlementSource: String, Codable, Sendable {
    case none
    case monthly
    case lifetime
}

nonisolated enum StoreKitPurchaseOutcome: Sendable {
    case purchased
    case restored
    case cancelled
    case pending
    case unavailable
    case failed
}

nonisolated struct StoreKitStatusMessage: Identifiable, Equatable, Sendable {
    let id: UUID
    let title: String
    let message: String

    init(title: String, message: String) {
        self.id = UUID()
        self.title = title
        self.message = message
    }
}

@Observable
@MainActor
final class StoreKitPurchaseManager {
    private static let persistedAdFreeKey: String = "memoryCleanerAI.storeKit.isAdFree"
    private static let persistedEntitlementSourceKey: String = "memoryCleanerAI.storeKit.entitlementSource"

    var products: [Product] = []
    var isLoadingProducts: Bool = false
    var hasLoadedProducts: Bool = false
    var isCheckingEntitlements: Bool = MonetizationFeatureFlags.ENABLE_MONETIZATION
    var isPurchasing: Bool = false
    var isRestoring: Bool = false
    var isAdFree: Bool = !MonetizationFeatureFlags.ENABLE_MONETIZATION || UserDefaults.standard.bool(forKey: StoreKitPurchaseManager.persistedAdFreeKey)
    var entitlementSource: AdFreeEntitlementSource = MonetizationFeatureFlags.ENABLE_MONETIZATION ? StoreKitPurchaseManager.persistedEntitlementSource() : .none
    var statusMessage: StoreKitStatusMessage?

    @ObservationIgnored private var transactionUpdatesTask: Task<Void, Never>?

    var lifetimeProduct: Product? {
        product(for: .removeAdsForever)
    }

    var monthlyProduct: Product? {
        product(for: .adFreeMonthly)
    }

    var lifetimePriceText: String {
        lifetimeProduct?.displayPrice ?? "$14.99"
    }

    var monthlyPriceText: String {
        guard let product = monthlyProduct else { return "$1.99/month" }
        return product.displayPrice + "/month"
    }

    var isEntitlementKnown: Bool {
        !isCheckingEntitlements
    }

    var canShowAds: Bool {
        MonetizationFeatureFlags.canRequestAds && isEntitlementKnown && !isAdFree
    }

    var statusText: String {
        guard MonetizationFeatureFlags.ENABLE_MONETIZATION else { return "Monetization Off" }
        switch entitlementSource {
        case .lifetime:
            return "Lifetime Ad-Free Active"
        case .monthly:
            return "Monthly Ad-Free Active"
        case .none:
            return "Free with ads"
        }
    }

    init() {
        guard MonetizationFeatureFlags.ENABLE_MONETIZATION else {
            isCheckingEntitlements = false
            isAdFree = true
            return
        }

        transactionUpdatesTask = listenForTransactionUpdates()
        Task {
            await refreshEntitlements()
            await loadProductsIfNeeded()
        }
    }

    deinit {
        transactionUpdatesTask?.cancel()
    }

    func loadProductsIfNeeded() async {
        guard MonetizationFeatureFlags.ENABLE_MONETIZATION else {
            isLoadingProducts = false
            hasLoadedProducts = true
            return
        }
        guard !hasLoadedProducts, !isLoadingProducts else { return }
        isLoadingProducts = true
        defer {
            isLoadingProducts = false
            hasLoadedProducts = true
        }

        do {
            let identifiers = StoreKitAdFreeProductID.allCases.map(\.rawValue)
            let loadedProducts = try await Product.products(for: identifiers)
            products = loadedProducts.sorted { lhs, rhs in
                productSortIndex(lhs.id) < productSortIndex(rhs.id)
            }
        } catch {
            statusMessage = StoreKitStatusMessage(
                title: "Purchases Unavailable",
                message: "Ad-free purchases could not be loaded right now. Please try again later."
            )
        }
    }

    @discardableResult
    func purchase(_ productID: StoreKitAdFreeProductID) async -> StoreKitPurchaseOutcome {
        guard MonetizationFeatureFlags.ENABLE_MONETIZATION else {
            statusMessage = StoreKitStatusMessage(title: "Purchases Disabled", message: "Ad-free purchases are temporarily unavailable, but the app will continue working normally.")
            return .unavailable
        }
        await loadProductsIfNeeded()
        guard let product = product(for: productID) else {
            statusMessage = StoreKitStatusMessage(
                title: "Purchase Unavailable",
                message: "This ad-free option is not available right now. Please try again later."
            )
            return .unavailable
        }

        isPurchasing = true
        defer { isPurchasing = false }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verificationResult):
                let transaction = try checkVerified(verificationResult)
                await applyVerifiedTransaction(transaction)
                await transaction.finish()
                await refreshEntitlements()
                statusMessage = successMessage(for: productID)
                return .purchased
            case .userCancelled:
                statusMessage = StoreKitStatusMessage(
                    title: "Purchase Canceled",
                    message: "No changes were made."
                )
                return .cancelled
            case .pending:
                statusMessage = StoreKitStatusMessage(
                    title: "Purchase Pending",
                    message: "Your purchase is pending approval. Ad-free access will activate after Apple confirms it."
                )
                return .pending
            @unknown default:
                statusMessage = StoreKitStatusMessage(
                    title: "Purchase Failed",
                    message: "Your purchase was not completed. Please try again."
                )
                return .failed
            }
        } catch {
            statusMessage = StoreKitStatusMessage(
                title: "Purchase Failed",
                message: "Your purchase was not completed. Please try again."
            )
            return .failed
        }
    }

    @discardableResult
    func restorePurchases() async -> StoreKitPurchaseOutcome {
        guard MonetizationFeatureFlags.ENABLE_MONETIZATION else {
            statusMessage = StoreKitStatusMessage(title: "Restore Disabled", message: "Purchase restore is temporarily unavailable.")
            return .unavailable
        }
        isRestoring = true
        defer { isRestoring = false }

        do {
            try await AppStore.sync()
            await refreshEntitlements()
            if isAdFree {
                statusMessage = StoreKitStatusMessage(
                    title: "Purchases Restored",
                    message: "Your ad-free access has been restored."
                )
                return .restored
            }

            statusMessage = StoreKitStatusMessage(
                title: "No Active Purchase Found",
                message: "We could not find an active ad-free purchase for this Apple ID."
            )
            return .unavailable
        } catch {
            statusMessage = StoreKitStatusMessage(
                title: "Restore Failed",
                message: "Please try again."
            )
            return .failed
        }
    }

    func refreshEntitlements() async {
        guard MonetizationFeatureFlags.ENABLE_MONETIZATION else {
            isCheckingEntitlements = false
            isAdFree = true
            entitlementSource = .none
            return
        }
        isCheckingEntitlements = true
        defer { isCheckingEntitlements = false }

        var ownsLifetime: Bool = false
        var hasActiveMonthly: Bool = false

        for await verificationResult in Transaction.currentEntitlements {
            guard let transaction = try? checkVerified(verificationResult) else { continue }
            guard transaction.revocationDate == nil else { continue }

            if transaction.productID == StoreKitAdFreeProductID.removeAdsForever.rawValue {
                ownsLifetime = true
            } else if transaction.productID == StoreKitAdFreeProductID.adFreeMonthly.rawValue {
                hasActiveMonthly = true
            }
        }

        let source: AdFreeEntitlementSource
        if ownsLifetime {
            source = .lifetime
        } else if hasActiveMonthly {
            source = .monthly
        } else {
            source = .none
        }

        persistEntitlement(source)
    }

    private func listenForTransactionUpdates() -> Task<Void, Never> {
        Task { [weak self] in
            for await verificationResult in Transaction.updates {
                guard let self else { return }
                do {
                    let transaction = try self.checkVerified(verificationResult)
                    await self.applyVerifiedTransaction(transaction)
                    await transaction.finish()
                    await self.refreshEntitlements()
                } catch {
                    await MainActor.run {
                        self.statusMessage = StoreKitStatusMessage(
                            title: "Purchase Verification Failed",
                            message: "Apple could not verify this purchase. Your access was not changed."
                        )
                    }
                }
            }
        }
    }

    private func product(for productID: StoreKitAdFreeProductID) -> Product? {
        products.first { $0.id == productID.rawValue }
    }

    private func checkVerified<T>(_ verificationResult: VerificationResult<T>) throws -> T {
        switch verificationResult {
        case .verified(let safeValue):
            return safeValue
        case .unverified:
            throw StoreKitVerificationError.failed
        }
    }

    private func applyVerifiedTransaction(_ transaction: Transaction) async {
        guard transaction.revocationDate == nil else {
            await refreshEntitlements()
            return
        }

        if transaction.productID == StoreKitAdFreeProductID.removeAdsForever.rawValue {
            persistEntitlement(.lifetime)
        } else if transaction.productID == StoreKitAdFreeProductID.adFreeMonthly.rawValue, entitlementSource != .lifetime {
            persistEntitlement(.monthly)
        }
    }

    private func persistEntitlement(_ source: AdFreeEntitlementSource) {
        entitlementSource = source
        isAdFree = source != .none
        UserDefaults.standard.set(isAdFree, forKey: Self.persistedAdFreeKey)
        UserDefaults.standard.set(source.rawValue, forKey: Self.persistedEntitlementSourceKey)
    }

    private func productSortIndex(_ productID: String) -> Int {
        switch productID {
        case StoreKitAdFreeProductID.removeAdsForever.rawValue:
            return 0
        case StoreKitAdFreeProductID.adFreeMonthly.rawValue:
            return 1
        default:
            return 99
        }
    }

    private func successMessage(for productID: StoreKitAdFreeProductID) -> StoreKitStatusMessage {
        switch productID {
        case .removeAdsForever:
            return StoreKitStatusMessage(
                title: "Lifetime Ad-Free Activated",
                message: "Ads have been removed forever."
            )
        case .adFreeMonthly:
            return StoreKitStatusMessage(
                title: "Ad-Free Activated",
                message: "Your ads have been removed."
            )
        }
    }

    private static func persistedEntitlementSource() -> AdFreeEntitlementSource {
        let rawValue = UserDefaults.standard.string(forKey: persistedEntitlementSourceKey) ?? AdFreeEntitlementSource.none.rawValue
        return AdFreeEntitlementSource(rawValue: rawValue) ?? .none
    }
}

nonisolated private enum StoreKitVerificationError: Error {
    case failed
}
