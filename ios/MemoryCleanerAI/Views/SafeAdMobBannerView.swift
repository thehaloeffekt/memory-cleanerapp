import GoogleMobileAds
import SwiftUI

struct SafeAdMobBannerView: View {
    var body: some View {
        Group {
            if let adUnitID = MonetizationFeatureFlags.bannerAdUnitID {
                GeometryReader { proxy in
                    let availableWidth = max(320, proxy.size.width)
                    let adSize = largeAnchoredAdaptiveBanner(width: availableWidth)

                    SafeAdMobBannerContainer(adUnitID: adUnitID, adSize: adSize)
                        .frame(width: adSize.size.width, height: adSize.size.height)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
                .frame(height: 96)
            } else {
                EmptyView()
            }
        }
        .task {
            SafeAdMobBootstrapper.startIfNeeded()
        }
    }
}

private struct SafeAdMobBannerContainer: UIViewRepresentable {
    let adUnitID: String
    let adSize: AdSize

    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: adSize)
        banner.adUnitID = adUnitID
        banner.delegate = context.coordinator
        banner.backgroundColor = .clear
        banner.load(Request())
        return banner
    }

    func updateUIView(_ banner: BannerView, context: Context) {
        guard banner.adUnitID != adUnitID || banner.adSize.size != adSize.size else { return }
        banner.adUnitID = adUnitID
        banner.adSize = adSize
        banner.load(Request())
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator: NSObject, BannerViewDelegate {
        func bannerViewDidReceiveAd(_ bannerView: BannerView) {}

        func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
            bannerView.isHidden = true
        }
    }
}

@MainActor
private enum SafeAdMobBootstrapper {
    private static var hasStarted: Bool = false

    static func startIfNeeded() {
        guard MonetizationFeatureFlags.canRequestAds, !hasStarted else { return }
        hasStarted = true
        MobileAds.shared.start()
    }
}
