import StoreKit
import SwiftUI

struct StoreKitAdFreePaywallView: View {
    let purchaseManager: StoreKitPurchaseManager
    let onClose: () -> Void

    @State private var isShowingManageSubscriptions: Bool = false

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                hero
                if purchaseManager.isLoadingProducts && !purchaseManager.hasLoadedProducts {
                    SectionLoadingCardView(title: "Loading Apple in-app purchases", rowCount: 2, showsHeader: true, showsMetricPills: false)
                } else {
                    VStack(spacing: 12) {
                        purchaseOption(
                            title: "Lifetime",
                            price: purchaseManager.lifetimePriceText,
                            subtitle: "One-time unlock to remove ads forever",
                            badge: "Best value",
                            productID: .removeAdsForever,
                            isHighlighted: true
                        )

                        purchaseOption(
                            title: "Monthly",
                            price: purchaseManager.monthlyPriceText,
                            subtitle: "$1.99/month to remove ads while active",
                            badge: "Flexible",
                            productID: .adFreeMonthly,
                            isHighlighted: false
                        )
                    }
                }

                restoreButton
                manageSubscriptionButton
                legalLinkGrid
                legalFooter
            }
            .padding(.horizontal, 20)
            .padding(.top, 22)
            .padding(.bottom, 34)
        }
        .scrollIndicators(.hidden)
        .background(AmbientBackgroundView().ignoresSafeArea())
        .safeAreaInset(edge: .top) {
            topBar
        }
        .manageSubscriptionsSheet(isPresented: $isShowingManageSubscriptions)
        .task {
            await purchaseManager.loadProductsIfNeeded()
            await purchaseManager.refreshEntitlements()
        }
    }

    private var topBar: some View {
        HStack {
            Text("Apple In-App Purchase")
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .textCase(.uppercase)
                .kerning(1.1)

            Spacer()

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                    .frame(width: 34, height: 34)
                    .background(AppPalette.elevatedBase.opacity(0.88), in: .circle)
                    .overlay { Circle().stroke(AppPalette.border.opacity(0.6), lineWidth: 1) }
            }
            .buttonStyle(PremiumPressButtonStyle())
            .accessibilityLabel("Close")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(AppPalette.background.opacity(0.88))
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: purchaseManager.isAdFree ? "checkmark.seal.fill" : "crown.fill")
                    .font(.system(size: 30, weight: .black))
                    .foregroundStyle(AppPalette.ink)
                    .frame(width: 62, height: 62)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 23, style: .continuous))
                    .shadow(color: AppPalette.acid.opacity(0.30), radius: 18, y: 10)

                VStack(alignment: .leading, spacing: 6) {
                    Text(purchaseManager.isAdFree ? "Ad-Free Active" : "Go Ad-Free")
                        .font(.system(size: 42, weight: .black, design: .rounded).width(.compressed))
                        .foregroundStyle(AppPalette.primaryText)
                        .lineLimit(2)
                        .minimumScaleFactor(0.78)

                    Text(purchaseManager.isAdFree ? purchaseManager.statusText : "Remove ads from Memory Cleaner AI using Apple’s native StoreKit purchase system. Sandbox/TestFlight purchases never charge real money.")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineSpacing(2)
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                benefitLine("No ads anywhere in the app", icon: "sparkles")
                benefitLine("$1.99/month or $14.99 lifetime", icon: "tag.fill")
                benefitLine("Apple sandbox-ready testing", icon: "checklist.checked")
            }
        }
        .padding(20)
        .memoryCard(cornerRadius: 34)
    }

    private func purchaseOption(title: String, price: String, subtitle: String, badge: String, productID: StoreKitAdFreeProductID, isHighlighted: Bool) -> some View {
        Button {
            Task { await purchaseManager.purchase(productID) }
        } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 8) {
                            Text(title)
                                .font(.title3.weight(.black))
                                .foregroundStyle(AppPalette.primaryText)
                            Text(badge)
                                .font(.caption2.weight(.black))
                                .foregroundStyle(isHighlighted ? AppPalette.ink : AppPalette.acid)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(isHighlighted ? AnyShapeStyle(AppPalette.actionGradient) : AnyShapeStyle(AppPalette.acid.opacity(0.12)), in: .capsule)
                        }

                        Text(subtitle)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(AppPalette.mutedText)
                    }

                    Spacer(minLength: 10)

                    Text(price)
                        .font(.system(.title3, weight: .black).width(.condensed))
                        .foregroundStyle(AppPalette.acid)
                        .multilineTextAlignment(.trailing)
                }

                Label(purchaseManager.isPurchasing ? "Processing with Apple…" : "Continue", systemImage: "apple.logo")
                    .font(.headline.weight(.black))
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .foregroundStyle(AppPalette.ink)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 25, style: .continuous))
                    .shadow(color: AppPalette.acid.opacity(0.22), radius: 16, y: 8)
            }
            .padding(16)
            .background(AppPalette.elevatedBase.opacity(isHighlighted ? 0.86 : 0.62), in: .rect(cornerRadius: 28, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(isHighlighted ? AppPalette.acid.opacity(0.72) : AppPalette.border.opacity(0.56), lineWidth: isHighlighted ? 1.5 : 1)
            }
        }
        .buttonStyle(PremiumPressButtonStyle())
        .disabled(purchaseManager.isPurchasing || purchaseManager.isAdFree)
        .opacity(purchaseManager.isAdFree ? 0.62 : 1)
    }

    private var restoreButton: some View {
        Button {
            Task { await purchaseManager.restorePurchases() }
        } label: {
            Label(purchaseManager.isRestoring ? "Restoring…" : "Restore Purchases", systemImage: "arrow.clockwise.circle.fill")
                .font(.headline.weight(.black))
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .foregroundStyle(AppPalette.acid)
                .premiumGlassControl(cornerRadius: 26)
        }
        .buttonStyle(PremiumPressButtonStyle())
        .disabled(purchaseManager.isRestoring)
    }

    private var manageSubscriptionButton: some View {
        Button {
            isShowingManageSubscriptions = true
        } label: {
            Label("Manage Subscription", systemImage: "slider.horizontal.3")
                .font(.headline.weight(.black))
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .foregroundStyle(AppPalette.acid)
                .premiumGlassControl(cornerRadius: 26)
        }
        .buttonStyle(PremiumPressButtonStyle())
    }

    private var legalLinkGrid: some View {
        HStack(spacing: 10) {
            legalLinkButton(title: "Privacy Policy", icon: "hand.raised.fill", url: privacyPolicyURL)
            legalLinkButton(title: "Terms", icon: "doc.text.fill", url: termsOfUseURL)
        }
    }

    private var legalFooter: some View {
        Text("Purchases and restores are handled by Apple StoreKit 2. Monthly subscriptions renew automatically until canceled in your Apple ID settings. Lifetime unlock is a one-time non-consumable purchase. Sandbox/TestFlight purchase testing does not charge real money.")
            .font(.caption2.weight(.medium))
            .foregroundStyle(AppPalette.mutedText)
            .multilineTextAlignment(.center)
            .lineSpacing(3)
            .padding(.horizontal, 8)
    }

    private var privacyPolicyURL: URL? {
        URL(string: "https://saltersoftwaresolutions.com/apps/memory-cleaner-ai/privacy")
    }

    private var termsOfUseURL: URL? {
        URL(string: "https://saltersoftwaresolutions.com/apps/memory-cleaner-ai/terms")
    }

    private func legalLinkButton(title: String, icon: String, url: URL?) -> some View {
        Button {
            guard let url else { return }
            UIApplication.shared.open(url)
        } label: {
            Label(title, systemImage: icon)
                .font(.caption.weight(.black))
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .foregroundStyle(AppPalette.primaryText)
                .background(AppPalette.elevatedBase.opacity(0.66), in: .rect(cornerRadius: 23, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 23, style: .continuous)
                        .stroke(AppPalette.border.opacity(0.58), lineWidth: 1)
                }
        }
        .buttonStyle(PremiumPressButtonStyle())
    }

    private func benefitLine(_ text: String, icon: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(width: 24, height: 24)
                .background(AppPalette.elevatedBase.opacity(0.72), in: .circle)
            Text(text)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppPalette.secondaryText)
            Spacer(minLength: 0)
        }
    }
}
