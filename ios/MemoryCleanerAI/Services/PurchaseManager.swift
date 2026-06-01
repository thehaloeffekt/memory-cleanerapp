import Foundation
import Observation
import StoreKit

@Observable
@MainActor
final class PurchaseManager {

    // MARK: - Observable State

    /// Whether the user currently has premium access (via either product).
    /// Authoritative value comes from Transaction.currentEntitlements; never trust the cache alone.
    private(set) var isPremium: Bool = false

    /// Loaded products from the App Store, for the paywall to display.
    private(set) var products: [Product] = []

    /// Convenience accessors for the two specific products (nil until loaded).
    var monthlyProduct: Product? {
        products.first { $0.id == StoreProducts.monthly }
    }
    var lifetimeProduct: Product? {
        products.first { $0.id == StoreProducts.lifetime }
    }

    /// State the paywall can render.
    enum PurchaseState: Equatable {
        case idle
        case purchasing
        case restoring
        case failed(String)
    }
    private(set) var purchaseState: PurchaseState = .idle

    /// True once start() has completed its first products+entitlements load,
    /// so UI can distinguish "still loading" from "loaded, genuinely no products".
    private(set) var hasLoaded: Bool = false

    // MARK: - Private

    /// Long-lived task consuming Transaction.updates. Held so it isn't deallocated.
    private var transactionListener: Task<Void, Never>?

    /// UX-hint cache to avoid a flash of "locked" UI during the ~100ms StoreKit takes
    /// to respond on launch. NEVER the source of truth for unlocking.
    private var isPremiumHint: Bool {
        get { UserDefaults.standard.bool(forKey: "memoryCleanerAI.isPremiumHint") }
        set { UserDefaults.standard.set(newValue, forKey: "memoryCleanerAI.isPremiumHint") }
    }

    // MARK: - Lifecycle

    init() {
        // Seed isPremium from the cached hint ONLY for initial UI (avoids flicker).
        // start() will immediately reconcile against the real entitlements.
        isPremium = isPremiumHint
        // Do NOT start the transaction listener here — see start().
    }

    /// Call exactly once at app launch from ContentView's .task.
    /// Starts the transaction listener, loads products, and reconciles entitlements.
    func start() async {
        // Start listening for transaction updates FIRST so we never miss one
        // that arrives during product loading.
        if transactionListener == nil {
            transactionListener = Task(priority: .background) { [weak self] in
                for await update in Transaction.updates {
                    await self?.handle(transactionResult: update)
                }
            }
        }
        await loadProducts()
        await refreshEntitlements()
        hasLoaded = true

        #if DEBUG
        print("[PurchaseManager] Loaded \(products.count) products: \(products.map(\.id)). isPremium=\(isPremium)")
        #endif
    }

    // No deinit cleanup needed: PurchaseManager is held as @State in ContentView
    // for the entire app lifetime and is never deallocated during runtime. The
    // Transaction.updates listener is intended to live for the whole process per
    // StoreKit 2 best practice, so there is no point at which we'd cancel it.

    // MARK: - Product Loading

    func loadProducts() async {
        do {
            let loaded = try await Product.products(for: StoreProducts.all)
            // Sort: monthly first, lifetime second, for stable paywall display.
            products = loaded.sorted { lhs, rhs in
                (lhs.id == StoreProducts.monthly) && (rhs.id != StoreProducts.monthly)
            }
        } catch {
            // Network or StoreKit error — keep products empty, let the paywall show a retry.
            // NEVER crash here (the original Rork crashes came from force-unwrapping empty products).
            products = []
        }
    }

    // MARK: - Entitlements

    /// Authoritative entitlement check. Iterates current entitlements, verifies each,
    /// sets isPremium if either product's entitlement is present and unrevoked.
    func refreshEntitlements() async {
        var entitled = false
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else {
                // Unverified — treat as not entitled. Do not trust.
                continue
            }
            // Revoked transactions (refunds) should not grant access.
            if transaction.revocationDate != nil {
                continue
            }
            // Expired subscriptions: currentEntitlements only includes active ones,
            // but double-check expiry for safety on the subscription product.
            if let expiration = transaction.expirationDate, expiration < Date() {
                continue
            }
            if transaction.productID == StoreProducts.monthly || transaction.productID == StoreProducts.lifetime {
                entitled = true
            }
        }
        isPremium = entitled
        isPremiumHint = entitled  // keep cache in sync for next launch's initial render
    }

    // MARK: - Purchase

    /// Purchase a product. Returns true on a verified successful purchase.
    @discardableResult
    func purchase(_ product: Product) async -> Bool {
        purchaseState = .purchasing
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                guard case .verified(let transaction) = verification else {
                    purchaseState = .failed("Purchase could not be verified.")
                    return false
                }
                await transaction.finish()
                await refreshEntitlements()
                purchaseState = .idle
                return true
            case .userCancelled:
                purchaseState = .idle
                return false
            case .pending:
                // e.g. Ask to Buy / SCA — entitlement will arrive via the listener later.
                purchaseState = .idle
                return false
            @unknown default:
                purchaseState = .idle
                return false
            }
        } catch {
            purchaseState = .failed("Purchase failed. Please try again.")
            return false
        }
    }

    // MARK: - Restore

    /// Restore purchases: sync with the App Store, then re-check entitlements.
    func restore() async {
        purchaseState = .restoring
        do {
            try await AppStore.sync()
            await refreshEntitlements()
            purchaseState = .idle
        } catch {
            // AppStore.sync throws if the user cancels the sign-in sheet — not a real error.
            await refreshEntitlements()
            purchaseState = .idle
        }
    }

    // MARK: - Transaction Updates

    /// Handles a transaction update from the long-lived listener
    /// (renewals, refunds, family-sharing changes, Ask-to-Buy approvals).
    private func handle(transactionResult: VerificationResult<Transaction>) async {
        guard case .verified(let transaction) = transactionResult else {
            return
        }
        await transaction.finish()
        await refreshEntitlements()
    }
}
