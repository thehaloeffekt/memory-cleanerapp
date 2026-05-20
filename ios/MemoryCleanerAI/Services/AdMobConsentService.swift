import Foundation
import GoogleMobileAds
import Observation
import UIKit
import UserMessagingPlatform

/// Coordinates privacy consent and starts Google Mobile Ads only after the ad gate allows it.
@Observable
@MainActor
final class AdMobConsentService {
    static let shared = AdMobConsentService()

    private(set) var canRequestAds: Bool = false
    private(set) var isPrivacyOptionsRequired: Bool = false
    private(set) var isPreparingConsent: Bool = false
    private(set) var didPrepareConsent: Bool = false
    private(set) var didStartMobileAds: Bool = false
    private(set) var isDisabledForSession: Bool = false
    private var loggedDisabledReason: String?

    private init() {}

    func prepareForAdsIfAllowed(reason: String) async {
        guard MonetizationConfig.adSystemEnabled else {
            disableAdsForSession(reason: "Ad system disabled by configuration")
            return
        }
        guard !isDisabledForSession else { return }
        guard MonetizationConfig.hasValidBannerAdUnitIdentifier else {
            disableAdsForSession(reason: "No valid AdMob banner unit identifier")
            return
        }
        guard UIApplication.shared.adMobTopMostViewController != nil else {
            #if DEBUG
            print("AdMob skipped: no root view controller yet for \(reason)")
            #endif
            return
        }
        guard !isPreparingConsent else { return }

        #if DEBUG
        print("AdMob prepare requested (\(reason)). testAds=\(MonetizationConfig.useTestAds)")
        #endif

        if didPrepareConsent {
            await startMobileAdsIfAllowed()
            return
        }

        isPreparingConsent = true
        defer { isPreparingConsent = false }

        let parameters = RequestParameters()
        parameters.isTaggedForUnderAgeOfConsent = false

        do {
            try await ConsentInformation.shared.requestConsentInfoUpdate(with: parameters)
            if let viewController = UIApplication.shared.adMobTopMostViewController {
                try await ConsentForm.loadAndPresentIfRequired(from: viewController)
            }
        } catch {
            #if DEBUG
            print("Ad consent unavailable; continuing without ads this session: \(error.localizedDescription)")
            #endif
            disableAdsForSession(reason: "Consent update failed")
            return
        }

        updateConsentState()
        didPrepareConsent = true
        await startMobileAdsIfAllowed()
    }

    func presentPrivacyOptions() async -> StoreAlert? {
        guard MonetizationConfig.adSystemEnabled else {
            return StoreAlert(title: "Ad Choices Unavailable", message: "Ad privacy choices are disabled in this development build.")
        }
        guard let viewController = UIApplication.shared.adMobTopMostViewController else {
            return StoreAlert(title: "Ad Choices Unavailable", message: "Ad privacy choices could not be opened right now. Please try again later.")
        }

        do {
            try await ConsentForm.presentPrivacyOptionsForm(from: viewController)
            updateConsentState()
            return nil
        } catch {
            return StoreAlert(title: "Ad Choices Unavailable", message: "Ad privacy choices could not be opened right now. Please try again later.")
        }
    }

    func disableAdsForSession(reason: String) {
        canRequestAds = false
        isDisabledForSession = true
        if loggedDisabledReason != reason {
            loggedDisabledReason = reason
            #if DEBUG
            print("AdMob disabled for session: \(reason)")
            #endif
        }
    }

    private func updateConsentState() {
        canRequestAds = ConsentInformation.shared.canRequestAds
        isPrivacyOptionsRequired = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
    }

    private func startMobileAdsIfAllowed() async {
        guard canRequestAds, !didStartMobileAds, !isDisabledForSession else { return }
        didStartMobileAds = true
        #if DEBUG
        print("AdMob initializing. testAds=\(MonetizationConfig.useTestAds)")
        #endif
        _ = await MobileAds.shared.start()
        #if DEBUG
        print("AdMob initialized")
        #endif
    }
}

extension UIApplication {
    var adMobTopMostViewController: UIViewController? {
        connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }?
            .rootViewController?
            .adMobTopMostPresentedViewController
    }
}

private extension UIViewController {
    var adMobTopMostPresentedViewController: UIViewController {
        if let presentedViewController {
            return presentedViewController.adMobTopMostPresentedViewController
        }
        if let navigationController = self as? UINavigationController, let visibleViewController = navigationController.visibleViewController {
            return visibleViewController.adMobTopMostPresentedViewController
        }
        if let tabBarController = self as? UITabBarController, let selectedViewController = tabBarController.selectedViewController {
            return selectedViewController.adMobTopMostPresentedViewController
        }
        return self
    }
}
