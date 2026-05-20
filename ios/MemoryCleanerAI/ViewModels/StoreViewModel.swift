import Foundation
import Observation
import RevenueCat
import UIKit

@Observable
@MainActor
final class StoreViewModel {
    var offerings: Offerings?
    var isLoading: Bool = false
    var isPurchasing: Bool = false
    var isRestoring: Bool = false
    var accessLevel: AdFreeAccessLevel = .free
    var alert: StoreAlert?
    private(set) var hasLoadedCustomerInfo: Bool = false
    private var didLoadOfferings: Bool = false
    private var lastRefreshDate: Date?

    var isAdFreeUser: Bool {
        accessLevel.isPremium
    }

    var currentOffering: Offering? {
        offerings?.current ?? offerings?.offering(identifier: MonetizationConfig.offeringIdentifier)
    }

    var monthlyPackage: Package? {
        package(matching: MonetizationConfig.monthlyProductIdentifier) ?? currentOffering?.monthly
    }

    var lifetimePackage: Package? {
        package(matching: MonetizationConfig.lifetimeProductIdentifier) ?? currentOffering?.lifetime
    }

    init() {
        RevenueCatConfigurationService.configure()
        guard RevenueCatConfigurationService.isConfigured else {
            accessLevel = .free
            hasLoadedCustomerInfo = true
            return
        }
        Task { await listenForCustomerInfoUpdates() }
        Task { await refresh() }
    }

    func refresh() async {
        guard ensureRevenueCatConfigured() else { return }
        guard !isLoading else { return }
        isLoading = true
        defer {
            isLoading = false
            lastRefreshDate = Date()
        }
        await refreshCustomerInfo()
        await fetchOfferings(shouldAlertOnFailure: false)
    }

    func refreshIfNeeded() async {
        if didLoadOfferings, let lastRefreshDate, Date().timeIntervalSince(lastRefreshDate) < 300 {
            await refreshCustomerInfo()
            return
        }
        await refresh()
    }

    func fetchOfferings(shouldAlertOnFailure: Bool = true) async {
        guard ensureRevenueCatConfigured(shouldAlertOnFailure: shouldAlertOnFailure) else { return }
        guard !didLoadOfferings || offerings == nil else { return }
        do {
            offerings = try await Purchases.shared.offerings()
            didLoadOfferings = true
        } catch {
            if shouldAlertOnFailure {
                alert = StoreAlert(
                    title: "Store Unavailable",
                    message: "Ad-free options could not be loaded right now. Please try again later."
                )
            }
        }
    }

    func purchase(_ package: Package) async {
        guard ensureRevenueCatConfigured(shouldAlertOnFailure: true) else { return }
        guard !isPurchasing else { return }
        isPurchasing = true
        defer { isPurchasing = false }

        do {
            let result = try await Purchases.shared.purchase(package: package)
            if result.userCancelled {
                alert = StoreAlert(title: "Purchase Canceled", message: "No changes were made.")
                return
            }

            updateAccessLevel(from: result.customerInfo)
            if isAdFreeUser {
                let isLifetime = package.storeProduct.productIdentifier == MonetizationConfig.lifetimeProductIdentifier
                alert = StoreAlert(
                    title: isLifetime ? "Lifetime Ad-Free Activated" : "Ad-Free Activated",
                    message: isLifetime ? "Ads have been removed forever." : "Your ads have been removed."
                )
            } else {
                alert = StoreAlert(title: "Purchase Pending", message: "Your purchase is still processing. Ad-free access will activate once Apple confirms it.")
            }
        } catch ErrorCode.purchaseCancelledError {
            alert = StoreAlert(title: "Purchase Canceled", message: "No changes were made.")
        } catch ErrorCode.paymentPendingError {
            alert = StoreAlert(title: "Purchase Pending", message: "Apple is still processing this purchase. Ad-free access will activate after approval.")
        } catch {
            alert = StoreAlert(title: "Purchase Failed", message: "Your purchase was not completed. Please try again.")
        }
    }

    func restorePurchases() async {
        guard ensureRevenueCatConfigured(shouldAlertOnFailure: true) else { return }
        guard !isRestoring else { return }
        isRestoring = true
        defer { isRestoring = false }

        do {
            let info = try await Purchases.shared.restorePurchases()
            updateAccessLevel(from: info)
            if isAdFreeUser {
                alert = StoreAlert(title: "Purchases Restored", message: "Your ad-free access has been restored.")
            } else {
                alert = StoreAlert(title: "No Active Purchase Found", message: "We could not find an active ad-free purchase for this Apple ID.")
            }
        } catch {
            alert = StoreAlert(title: "Restore Failed", message: "Please try again.")
        }
    }

    func refreshCustomerInfo() async {
        guard ensureRevenueCatConfigured() else { return }
        do {
            let info = try await Purchases.shared.customerInfo()
            updateAccessLevel(from: info)
            hasLoadedCustomerInfo = true
        } catch {
            accessLevel = .free
            hasLoadedCustomerInfo = true
            #if DEBUG
            print("RevenueCat customer info unavailable; treating user as free for this session: \(error.localizedDescription)")
            #endif
        }
    }

    func manageSubscription() {
        guard let url = MonetizationConfig.subscriptionManagementURL else { return }
        UIApplication.shared.open(url)
    }

    private func listenForCustomerInfoUpdates() async {
        guard ensureRevenueCatConfigured() else { return }
        for await info in Purchases.shared.customerInfoStream {
            updateAccessLevel(from: info)
        }
    }

    @discardableResult
    private func ensureRevenueCatConfigured(shouldAlertOnFailure: Bool = false) -> Bool {
        RevenueCatConfigurationService.configure()
        guard RevenueCatConfigurationService.isConfigured else {
            accessLevel = .free
            hasLoadedCustomerInfo = true
            if shouldAlertOnFailure {
                alert = StoreAlert(
                    title: "Store Unavailable",
                    message: "Ad-free options could not be loaded right now. Please try again later."
                )
            }
            return false
        }
        return true
    }

    private func package(matching productIdentifier: String) -> Package? {
        currentOffering?.availablePackages.first { package in
            package.storeProduct.productIdentifier == productIdentifier
        }
    }

    private func updateAccessLevel(from customerInfo: CustomerInfo) {
        hasLoadedCustomerInfo = true
        guard customerInfo.entitlements[MonetizationConfig.entitlementIdentifier]?.isActive == true else {
            accessLevel = .free
            return
        }

        let productIdentifier = customerInfo.entitlements[MonetizationConfig.entitlementIdentifier]?.productIdentifier
        if productIdentifier == MonetizationConfig.lifetimeProductIdentifier {
            accessLevel = .lifetime
        } else if productIdentifier == MonetizationConfig.monthlyProductIdentifier {
            accessLevel = .monthly
        } else {
            accessLevel = .unknownPremium
        }
    }
}

nonisolated struct StoreAlert: Identifiable, Equatable {
    let id: UUID = UUID()
    let title: String
    let message: String
}
