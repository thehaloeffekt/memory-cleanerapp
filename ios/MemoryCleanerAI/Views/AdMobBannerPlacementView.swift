import GoogleMobileAds
import SwiftUI
import UIKit

nonisolated enum AdMobPlacement: String, Sendable {
    case clean
    case review
    case insights
    case profile

    var title: String {
        switch self {
        case .clean:
            "Sponsored storage tip"
        case .review:
            "Sponsored"
        case .insights:
            "Sponsored insight"
        case .profile:
            "Sponsored"
        }
    }
}

struct AdMobBannerPlacementView: View {
    let store: StoreViewModel
    let placement: AdMobPlacement

    @State private var adConsent = AdMobConsentService.shared
    @State private var adGate = AdMobLoadGateService.shared
    @State private var didLoadAd: Bool = false
    @State private var didFailToLoadAd: Bool = false
    @State private var failedLoadAttempts: Int = 0
    @State private var retrySeed: Int = 0
    @State private var isShowingPaywall: Bool = false

    var body: some View {
        Group {
            if shouldShowAdContainer {
                VStack(alignment: .leading, spacing: 10) {
                    header
                    bannerSlot
                }
                .padding(14)
                .memoryCard(cornerRadius: 24)
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(AppPalette.border.opacity(0.46), lineWidth: 1)
                        .allowsHitTesting(false)
                }
                .transition(.opacity.combined(with: .scale(scale: 0.98)))
            }
        }
        .task(id: adGate.canLoadAds) {
            guard adGate.canLoadAds, !store.isAdFreeUser else { return }
            await adConsent.prepareForAdsIfAllowed(reason: "\(placement.rawValue) banner visible")
        }
        .onChange(of: store.isAdFreeUser) { _, isAdFree in
            if isAdFree {
                didLoadAd = false
                didFailToLoadAd = true
            }
        }
        .fullScreenCover(isPresented: $isShowingPaywall) {
            PaywallView(store: store)
        }
        .animation(.snappy(duration: 0.22), value: store.isAdFreeUser)
        .animation(.snappy(duration: 0.22), value: didFailToLoadAd)
        .animation(.snappy(duration: 0.22), value: adGate.canLoadAds)
    }

    private var shouldShowAdContainer: Bool {
        adGate.canLoadAds && !store.isAdFreeUser && !didFailToLoadAd && adConsent.canRequestAds && MonetizationConfig.hasValidBannerAdUnitIdentifier
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text(placement.title)
                .font(.caption2.weight(.black))
                .textCase(.uppercase)
                .kerning(0.8)
                .foregroundStyle(AppPalette.mutedText)

            Spacer(minLength: 0)

            Button {
                isShowingPaywall = true
            } label: {
                Text("Remove Ads")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.acid)
            }
            .buttonStyle(.plain)
        }
    }

    private var bannerSlot: some View {
        GeometryReader { geometry in
            let width = min(max(geometry.size.width, 320), 520)
            let adSize = largeAnchoredAdaptiveBanner(width: width)

            HStack {
                Spacer(minLength: 0)
                AdMobBannerRepresentable(
                    adSize: adSize,
                    adUnitIdentifier: MonetizationConfig.activeBannerAdUnitIdentifier,
                    rootViewController: UIApplication.shared.adMobTopMostViewController,
                    retrySeed: retrySeed,
                    onLoaded: handleAdLoaded,
                    onFailed: handleAdFailed
                )
                .frame(width: adSize.size.width, height: adSize.size.height)
                .opacity(didLoadAd ? 1 : 0.01)
                .id("\(placement.rawValue)-\(retrySeed)")
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: adSize.size.height)
        }
        .frame(height: 92)
        .clipped()
        .accessibilityLabel("Advertisement")
    }

    private func handleAdLoaded() {
        failedLoadAttempts = 0
        didFailToLoadAd = false
        didLoadAd = true
        #if DEBUG
        print("AdMob banner loaded for \(placement.rawValue)")
        #endif
    }

    private func handleAdFailed() {
        didLoadAd = false
        failedLoadAttempts += 1
        #if DEBUG
        print("AdMob banner failed for \(placement.rawValue). attempt=\(failedLoadAttempts)")
        #endif
        guard failedLoadAttempts < 2, adGate.canLoadAds, !store.isAdFreeUser else {
            didFailToLoadAd = true
            if failedLoadAttempts >= 2 {
                adConsent.disableAdsForSession(reason: "Banner failed after one retry")
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard adGate.canLoadAds, !store.isAdFreeUser else { return }
            retrySeed += 1
        }
    }
}

private struct AdMobBannerRepresentable: UIViewRepresentable {
    typealias UIViewType = BannerView

    let adSize: AdSize
    let adUnitIdentifier: String
    let rootViewController: UIViewController?
    let retrySeed: Int
    let onLoaded: () -> Void
    let onFailed: () -> Void

    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: adSize)
        banner.delegate = context.coordinator
        guard MonetizationConfig.isValidAdUnitIdentifier(adUnitIdentifier), let rootViewController else {
            Task { @MainActor in onFailed() }
            return banner
        }
        banner.adUnitID = adUnitIdentifier
        banner.rootViewController = rootViewController
        #if DEBUG
        print("AdMob banner mounting. retrySeed=\(retrySeed) testAds=\(MonetizationConfig.useTestAds)")
        #endif
        banner.load(AdMobBannerRepresentable.nonPersonalizedRequest())
        return banner
    }

    func updateUIView(_ uiView: BannerView, context: Context) {
        uiView.rootViewController = rootViewController
        if MonetizationConfig.isValidAdUnitIdentifier(adUnitIdentifier), uiView.adUnitID != adUnitIdentifier {
            uiView.adUnitID = adUnitIdentifier
        }
        if uiView.adSize.size != adSize.size {
            uiView.adSize = adSize
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onLoaded: onLoaded, onFailed: onFailed)
    }

    static func nonPersonalizedRequest() -> Request {
        let request = Request()
        let extras = Extras()
        extras.additionalParameters = ["npa": "1"]
        request.register(extras)
        return request
    }

    @MainActor
    final class Coordinator: NSObject, BannerViewDelegate {
        let onLoaded: () -> Void
        let onFailed: () -> Void

        init(onLoaded: @escaping () -> Void, onFailed: @escaping () -> Void) {
            self.onLoaded = onLoaded
            self.onFailed = onFailed
        }

        func bannerViewDidReceiveAd(_ bannerView: BannerView) {
            onLoaded()
        }

        func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
            #if DEBUG
            print("AdMob banner failed: \(error.localizedDescription)")
            #endif
            onFailed()
        }
    }
}

