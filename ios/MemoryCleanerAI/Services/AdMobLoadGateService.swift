import Foundation
import Observation

/// Central gate that decides when Google ads are allowed to initialize and render.
@Observable
@MainActor
final class AdMobLoadGateService {
    static let shared = AdMobLoadGateService()

    private(set) var appIsReady: Bool = false
    private(set) var dashboardVisible: Bool = false
    private(set) var initialScanComplete: Bool = false
    private(set) var revenueCatLoaded: Bool = false
    private(set) var isAdFreeUser: Bool = false
    private(set) var isSensitiveFlowActive: Bool = false
    private(set) var didPassDashboardDelay: Bool = false
    private(set) var lastBlockReason: String = "Ads are waiting for the app to finish loading."

    @ObservationIgnored private var dashboardDelayTask: Task<Void, Never>?
    @ObservationIgnored private var lastLoggedCanLoadAds: Bool?
    @ObservationIgnored private var lastLoggedBlockReason: String?

    private init() {}

    var canLoadAds: Bool {
        MonetizationConfig.adSystemEnabled &&
        appIsReady &&
        dashboardVisible &&
        initialScanComplete &&
        revenueCatLoaded &&
        !isAdFreeUser &&
        !isSensitiveFlowActive &&
        didPassDashboardDelay &&
        MonetizationConfig.hasValidBannerAdUnitIdentifier &&
        !AdMobConsentService.shared.isDisabledForSession
    }

    func update(
        appIsReady: Bool,
        dashboardVisible: Bool,
        initialScanComplete: Bool,
        revenueCatLoaded: Bool,
        isAdFreeUser: Bool,
        isSensitiveFlowActive: Bool
    ) {
        self.appIsReady = appIsReady
        self.dashboardVisible = dashboardVisible
        self.initialScanComplete = initialScanComplete
        self.revenueCatLoaded = revenueCatLoaded
        self.isAdFreeUser = isAdFreeUser
        self.isSensitiveFlowActive = isSensitiveFlowActive
        lastBlockReason = currentBlockReason

        if isReadyForDelay {
            scheduleDashboardDelayIfNeeded()
        } else {
            resetDashboardDelay()
        }

        logGateStateIfChanged()
    }

    private var isReadyForDelay: Bool {
        MonetizationConfig.adSystemEnabled &&
        appIsReady &&
        dashboardVisible &&
        initialScanComplete &&
        revenueCatLoaded &&
        !isAdFreeUser &&
        !isSensitiveFlowActive &&
        MonetizationConfig.hasValidBannerAdUnitIdentifier &&
        !AdMobConsentService.shared.isDisabledForSession
    }

    private var currentBlockReason: String {
        if !MonetizationConfig.adSystemEnabled { return "Ad system disabled by configuration." }
        if !MonetizationConfig.hasValidBannerAdUnitIdentifier { return "No valid banner ad unit configured." }
        if AdMobConsentService.shared.isDisabledForSession { return "AdMob disabled for this session." }
        if !appIsReady { return "App launch flow is not complete." }
        if !dashboardVisible { return "Clean dashboard is not visible." }
        if !initialScanComplete { return "Initial scan is still running or not settled." }
        if !revenueCatLoaded { return "Ad-free entitlement status is still loading." }
        if isAdFreeUser { return "User is ad-free." }
        if isSensitiveFlowActive { return "Sensitive cleanup flow is active." }
        if !didPassDashboardDelay { return "Waiting for dashboard ad delay." }
        return "Ads may load."
    }

    private func scheduleDashboardDelayIfNeeded() {
        guard !didPassDashboardDelay, dashboardDelayTask == nil else { return }
        #if DEBUG
        print("AdMob gate: starting \(Int(MonetizationConfig.adLoadDelaySeconds))s Clean dashboard delay")
        #endif
        dashboardDelayTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(MonetizationConfig.adLoadDelaySeconds))
            await MainActor.run {
                guard let self, self.isReadyForDelay else { return }
                self.didPassDashboardDelay = true
                self.dashboardDelayTask = nil
                self.lastBlockReason = self.currentBlockReason
                self.logGateStateIfChanged()
            }
        }
    }

    private func resetDashboardDelay() {
        dashboardDelayTask?.cancel()
        dashboardDelayTask = nil
        if didPassDashboardDelay {
            #if DEBUG
            print("AdMob gate: dashboard delay reset")
            #endif
        }
        didPassDashboardDelay = false
    }

    private func logGateStateIfChanged() {
        let canLoad = canLoadAds
        guard lastLoggedCanLoadAds != canLoad || lastLoggedBlockReason != lastBlockReason else { return }
        lastLoggedCanLoadAds = canLoad
        lastLoggedBlockReason = lastBlockReason
        #if DEBUG
        print("AdMob gate canLoadAds=\(canLoad) reason=\(lastBlockReason) appReady=\(appIsReady) dashboardVisible=\(dashboardVisible) initialScanComplete=\(initialScanComplete) revenueCatLoaded=\(revenueCatLoaded) adFree=\(isAdFreeUser) sensitive=\(isSensitiveFlowActive) testAds=\(MonetizationConfig.useTestAds)")
        #endif
    }
}
