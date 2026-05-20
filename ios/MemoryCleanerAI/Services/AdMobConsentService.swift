import Foundation
import GoogleMobileAds
import Observation
import UIKit
import UserMessagingPlatform

/// Coordinates privacy consent and starts Google Mobile Ads only when ads may be requested.
@Observable
@MainActor
final class AdMobConsentService {
    static let shared = AdMobConsentService()

    private(set) var canRequestAds: Bool = false
    private(set) var isPrivacyOptionsRequired: Bool = false
    private(set) var isPreparingConsent: Bool = false
    private(set) var didPrepareConsent: Bool = false
    private(set) var didStartMobileAds: Bool = false

    private init() {}

    func prepareForAds() async {
        guard !isPreparingConsent else { return }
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
            print("Ad consent unavailable: \(error.localizedDescription)")
            #endif
        }

        updateConsentState()
        didPrepareConsent = true
        await startMobileAdsIfAllowed()
    }

    func presentPrivacyOptions() async -> StoreAlert? {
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

    private func updateConsentState() {
        canRequestAds = ConsentInformation.shared.canRequestAds
        isPrivacyOptionsRequired = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
    }

    private func startMobileAdsIfAllowed() async {
        guard canRequestAds, !didStartMobileAds else { return }
        didStartMobileAds = true
        _ = await MobileAds.shared.start()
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
