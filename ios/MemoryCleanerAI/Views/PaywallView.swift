import SwiftUI
import StoreKit

struct PaywallView: View {
    let purchaseManager: PurchaseManager
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    private enum Tier {
        case monthly
        case lifetime
    }

    @State private var selectedTier: Tier = .monthly

    var body: some View {
        ZStack {
            AppPalette.heroGradient
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 24) {
                    closeButton
                    heroSection
                    featureBullets
                    productSection
                    primaryCTA
                    restoreButton
                    errorMessage
                    disclosureBlock
                }
                .padding(.horizontal, 22)
                .padding(.top, 12)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
        }
    }

    // MARK: - Close

    private var closeButton: some View {
        HStack {
            Spacer()
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.secondaryText)
                    .frame(width: 38, height: 38)
                    .premiumGlassControl(cornerRadius: 19)
            }
            .buttonStyle(PremiumPressButtonStyle())
        }
    }

    // MARK: - Hero

    private var heroSection: some View {
        VStack(spacing: 14) {
            Image(systemName: "wand.and.stars")
                .font(.system(size: 56, weight: .black))
                .foregroundStyle(AppPalette.acid)
                .shadow(color: AppPalette.acid.opacity(0.40), radius: 18, y: 8)

            Text("Unlock Memory Cleaner AI")
                .font(.largeTitle.weight(.black))
                .foregroundStyle(AppPalette.primaryText)
                .multilineTextAlignment(.center)

            Text("Clean up duplicates, screenshots, large videos, and contacts. Free up space in seconds.")
                .font(.headline)
                .foregroundStyle(AppPalette.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Features

    private var featureBullets: some View {
        VStack(alignment: .leading, spacing: 12) {
            featureRow("Remove duplicate & similar photos")
            featureRow("Clear out old screenshots & blurry shots")
            featureRow("Compress and clean up large videos")
            featureRow("Merge and tidy duplicate contacts")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func featureRow(_ text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.headline.weight(.bold))
                .foregroundStyle(AppPalette.acid)
            Text(text)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppPalette.primaryText)
            Spacer(minLength: 0)
        }
    }

    // MARK: - Products

    @ViewBuilder
    private var productSection: some View {
        if !purchaseManager.hasLoaded {
            ProgressView()
                .tint(AppPalette.acid)
                .frame(maxWidth: .infinity)
                .frame(height: 140)
        } else if purchaseManager.products.isEmpty {
            unavailableSection
        } else {
            VStack(spacing: 14) {
                monthlyCard
                lifetimeCard
            }
        }
    }

    private var unavailableSection: some View {
        VStack(spacing: 12) {
            Text("Unable to load options")
                .font(.headline.weight(.bold))
                .foregroundStyle(AppPalette.primaryText)
            Text("Check your connection and try again.")
                .font(.caption.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
            Button {
                Task { await purchaseManager.loadProducts() }
            } label: {
                Text("Retry")
                    .font(.subheadline.weight(.black))
                    .foregroundStyle(AppPalette.ink)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(AppPalette.actionGradient, in: .capsule)
            }
            .buttonStyle(PremiumPressButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }

    private var monthlyCard: some View {
        productCard(
            tier: .monthly,
            title: "Monthly",
            priceText: purchaseManager.monthlyProduct.map { "\($0.displayPrice)/month" } ?? "—",
            subtitle: "Cancel anytime",
            tag: "RECOMMENDED",
            trialBadge: freeTrialText.map { "\($0) Free" }
        )
    }

    private var lifetimeCard: some View {
        productCard(
            tier: .lifetime,
            title: "Lifetime",
            priceText: purchaseManager.lifetimeProduct.map { "\($0.displayPrice) one-time" } ?? "—",
            subtitle: "Pay once, yours forever",
            tag: "BEST VALUE",
            trialBadge: nil
        )
    }

    private func productCard(
        tier: Tier,
        title: String,
        priceText: String,
        subtitle: String,
        tag: String,
        trialBadge: String?
    ) -> some View {
        let isSelected = selectedTier == tier

        return Button {
            withAnimation(.snappy(duration: 0.18)) {
                selectedTier = tier
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title)
                        .font(.title3.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                    Spacer()
                    Text(tag)
                        .font(.caption2.weight(.black))
                        .foregroundStyle(AppPalette.ink)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(AppPalette.actionGradient, in: .capsule)
                }

                HStack(spacing: 8) {
                    Text(priceText)
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.acid)
                    if let trialBadge {
                        Text(trialBadge.uppercased())
                            .font(.caption2.weight(.black))
                            .foregroundStyle(AppPalette.ink)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(AppPalette.acid, in: .capsule)
                    }
                }

                Text(subtitle)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .memoryCard(cornerRadius: 24)
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(isSelected ? AppPalette.acid : Color.clear, lineWidth: 2)
            }
            .shadow(color: isSelected ? AppPalette.acid.opacity(0.28) : .clear, radius: 16, y: 8)
        }
        .buttonStyle(PremiumPressButtonStyle())
    }

    // MARK: - Primary CTA

    private var primaryCTA: some View {
        Button {
            guard let product = selectedProduct else { return }
            Task {
                let success = await purchaseManager.purchase(product)
                if success && purchaseManager.isPremium {
                    dismiss()
                }
            }
        } label: {
            Group {
                if purchaseManager.purchaseState == .purchasing {
                    ProgressView()
                        .tint(AppPalette.ink)
                } else {
                    Text(ctaLabel)
                        .font(.headline.weight(.black))
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .foregroundStyle(AppPalette.ink)
            .background(AppPalette.actionGradient, in: .rect(cornerRadius: 28, style: .continuous))
            .shadow(color: AppPalette.acid.opacity(0.28), radius: 18, y: 10)
        }
        .buttonStyle(PremiumPressButtonStyle())
        .disabled(selectedProduct == nil || purchaseManager.purchaseState == .purchasing)
        .opacity((selectedProduct == nil || purchaseManager.purchaseState == .purchasing) ? 0.6 : 1)
    }

    private var ctaLabel: String {
        switch selectedTier {
        case .monthly:
            if let trial = freeTrialText {
                return "Start \(trial) Free Trial"
            }
            if let price = purchaseManager.monthlyProduct?.displayPrice {
                return "Subscribe — \(price)/month"
            }
            return "Subscribe"
        case .lifetime:
            if let price = purchaseManager.lifetimeProduct?.displayPrice {
                return "Unlock Lifetime — \(price)"
            }
            return "Unlock Lifetime"
        }
    }

    // MARK: - Restore

    private var restoreButton: some View {
        Button {
            Task {
                await purchaseManager.restore()
                if purchaseManager.isPremium {
                    dismiss()
                }
            }
        } label: {
            Text(purchaseManager.purchaseState == .restoring ? "Restoring…" : "Restore Purchases")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppPalette.secondaryText)
                .frame(minHeight: 44)
        }
        .buttonStyle(PremiumPressButtonStyle())
        .disabled(purchaseManager.purchaseState == .restoring)
    }

    // MARK: - Error

    @ViewBuilder
    private var errorMessage: some View {
        if case .failed(let message) = purchaseManager.purchaseState {
            Text(message)
                .font(.footnote.weight(.medium))
                .foregroundStyle(AppPalette.danger)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Disclosure (App Store Guideline 3.1.2)

    private var disclosureBlock: some View {
        VStack(spacing: 10) {
            Text(disclosureText)
                .font(.caption2)
                .foregroundStyle(AppPalette.mutedText)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 18) {
                Button("Terms of Use") { openURL(LegalLinks.termsOfUse) }
                Button("Privacy Policy") { openURL(LegalLinks.privacyPolicy) }
            }
            .font(.caption2.weight(.bold))
            .foregroundStyle(AppPalette.secondaryText)
        }
        .padding(.top, 4)
    }

    private var disclosureText: String {
        var text = "Payment will be charged to your Apple Account at confirmation of purchase. "
            + "Subscription automatically renews unless cancelled at least 24 hours before the end of the current period. "
            + "Your account will be charged for renewal within 24 hours prior to the end of the current period. "
            + "You can manage and cancel subscriptions in your App Store account settings."
        if freeTrialText != nil {
            text += " Any unused portion of a free trial is forfeited when purchasing a subscription."
        }
        return text
    }

    // MARK: - Selection

    private var selectedProduct: Product? {
        selectedTier == .monthly ? purchaseManager.monthlyProduct : purchaseManager.lifetimeProduct
    }

    // MARK: - Introductory Offer

    /// Human-readable free-trial text derived from the monthly product's introductory offer.
    /// Returns nil if there's no introductory offer (so the UI can fall back to non-trial copy).
    private var freeTrialText: String? {
        guard let offer = purchaseManager.monthlyProduct?.subscription?.introductoryOffer,
              offer.paymentMode == .freeTrial else {
            return nil
        }
        let period = offer.period
        let unitText: String
        switch period.unit {
        case .day: unitText = period.value == 1 ? "day" : "days"
        case .week: unitText = period.value == 1 ? "week" : "weeks"
        case .month: unitText = period.value == 1 ? "month" : "months"
        case .year: unitText = period.value == 1 ? "year" : "years"
        @unknown default: unitText = "days"
        }
        // A 1-week offer reads as "7 days" for clarity in the CTA.
        if period.unit == .week {
            return "\(period.value * 7)-Day"
        }
        return "\(period.value)-\(unitText.capitalized)"
    }
}

#Preview {
    @Previewable @State var manager = PurchaseManager()
    PaywallView(purchaseManager: manager)
        .task { await manager.start() }
}
