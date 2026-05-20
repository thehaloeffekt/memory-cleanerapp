import Foundation
import GoogleMobileAds
import Observation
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
            try await ConsentForm.loadAndPresentIfRequired(from: nil)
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
        do {
            try await ConsentForm.presentPrivacyOptionsForm(from: nil)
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
