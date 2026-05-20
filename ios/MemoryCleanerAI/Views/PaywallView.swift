import RevenueCat
import SwiftUI

struct PaywallView: View {
    let store: StoreViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var selectedPlan: AdFreePlan = .lifetime

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackgroundView()

                ScrollView {
                    VStack(spacing: 22) {
                        heroSection
                        benefitsSection
                        pricingSection
                        continueButton
                        restoreButton
                        footerLinks
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 34)
                }
                .scrollIndicators(.hidden)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Maybe Later") { dismiss() }
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppPalette.acid)
                }
            }
            .task { await store.refreshIfNeeded() }
            .onChange(of: store.isAdFreeUser) { _, isPremium in
                if isPremium { dismiss() }
            }
            .alert(item: alertBinding) { alert in
                Alert(title: Text(alert.title), message: Text(alert.message), dismissButton: .default(Text("OK")))
            }
        }
        .tint(AppPalette.acid)
    }

    private var heroSection: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(AppPalette.acid.opacity(0.18))
                    .frame(width: 108, height: 108)
                    .blur(radius: 24)
                Image(systemName: "sparkles.rectangle.stack.fill")
                    .font(.system(size: 48, weight: .black))
                    .foregroundStyle(AppPalette.acid)
                    .shadow(color: AppPalette.acid.opacity(0.50), radius: 18)
            }
            .frame(height: 92)

            VStack(spacing: 7) {
                Text("Go Ad-Free")
                    .font(.system(size: 42, weight: .black, design: .rounded).width(.compressed))
                    .foregroundStyle(AppPalette.primaryText)
                    .multilineTextAlignment(.center)
                Text("Remove ads from Memory Cleaner AI.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 18)
    }

    private var benefitsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            benefitRow("No ads anywhere in the app", icon: "nosign")
            benefitRow("Cleaner review experience", icon: "square.stack.3d.up.fill")
            benefitRow("No banners while organizing storage", icon: "rectangle.compress.vertical")
            benefitRow("Supports future app improvements", icon: "heart.fill")
        }
        .padding(18)
        .memoryCard(cornerRadius: 28)
    }

    private var pricingSection: some View {
        VStack(spacing: 12) {
            if store.isLoading && store.monthlyPackage == nil && store.lifetimePackage == nil {
                PricingLoadingCard(title: "Loading monthly plan")
                PricingLoadingCard(title: "Loading lifetime plan")
            } else {
                planCard(
                    plan: .monthly,
                    package: store.monthlyPackage,
                    fallbackPrice: "$1.99/month",
                    subtitle: "Remove ads while active"
                )
                planCard(
                    plan: .lifetime,
                    package: store.lifetimePackage,
                    fallbackPrice: "$14.99 one-time",
                    subtitle: "Remove ads forever"
                )
            }
        }
        .animation(.snappy(duration: 0.20), value: store.isLoading)
    }

    private func planCard(plan: AdFreePlan, package: Package?, fallbackPrice: String, subtitle: String) -> some View {
        let isSelected = selectedPlan == plan
        let priceText = package?.storeProduct.localizedPriceString ?? fallbackPrice
        let title = package?.storeProduct.localizedTitle ?? plan.title

        return Button {
            withAnimation(.snappy(duration: 0.18)) {
                selectedPlan = plan
            }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3.weight(.black))
                    .foregroundStyle(isSelected ? AppPalette.acid : AppPalette.mutedText)

                VStack(alignment: .leading, spacing: 5) {
                    Text(title)
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                    Text(subtitle)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                }

                Spacer(minLength: 10)

                Text(priceText)
                    .font(.system(.title3, weight: .black).width(.condensed))
                    .foregroundStyle(AppPalette.acid)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            .padding(16)
            .background(AppPalette.elevatedBase.opacity(isSelected ? 0.88 : 0.56), in: .rect(cornerRadius: 24, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(isSelected ? AppPalette.acid.opacity(0.72) : AppPalette.border.opacity(0.54), lineWidth: isSelected ? 1.4 : 1)
            }
            .shadow(color: isSelected ? AppPalette.acid.opacity(0.22) : .clear, radius: 18, y: 10)
        }
        .buttonStyle(PremiumPressButtonStyle())
        .accessibilityLabel("Select \(plan.title) plan")
    }

    private var continueButton: some View {
        Button {
            Task { await purchaseSelectedPlan() }
        } label: {
            HStack(spacing: 10) {
                if store.isPurchasing {
                    ProgressView()
                        .tint(AppPalette.ink)
                }
                Text(store.isPurchasing ? "Processing…" : "Continue")
                Image(systemName: "chevron.right")
            }
            .font(.headline.weight(.black))
            .foregroundStyle(AppPalette.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .background(AppPalette.actionGradient, in: .rect(cornerRadius: 29, style: .continuous))
            .shadow(color: AppPalette.acid.opacity(0.30), radius: 22, y: 12)
        }
        .buttonStyle(PremiumPressButtonStyle())
        .disabled(store.isPurchasing || selectedPackage == nil)
        .opacity(selectedPackage == nil ? 0.62 : 1)
    }

    private var restoreButton: some View {
        Button {
            Task { await store.restorePurchases() }
        } label: {
            Label(store.isRestoring ? "Restoring…" : "Restore Purchases", systemImage: "arrow.clockwise.circle.fill")
                .font(.subheadline.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .premiumGlassControl(cornerRadius: 24)
        }
        .buttonStyle(PremiumPressButtonStyle())
        .disabled(store.isRestoring)
    }

    private var footerLinks: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                linkButton("Terms of Use", url: MonetizationConfig.termsOfUseURL)
                Text("•")
                    .foregroundStyle(AppPalette.mutedText)
                linkButton("Privacy Policy", url: MonetizationConfig.privacyPolicyURL)
            }
            Text("Purchases are processed by Apple. Monthly subscriptions renew automatically until canceled.")
                .font(.caption2.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
        }
    }

    private func benefitRow(_ title: String, icon: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.subheadline.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 34, height: 34)
                .background(AppPalette.actionGradient, in: .circle)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppPalette.primaryText.opacity(0.92))
            Spacer(minLength: 0)
        }
    }

    private func linkButton(_ title: String, url: URL?) -> some View {
        Button {
            guard let url else { return }
            UIApplication.shared.open(url)
        } label: {
            Text(title)
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.acid)
        }
        .buttonStyle(.plain)
    }

    private var selectedPackage: Package? {
        switch selectedPlan {
        case .monthly:
            store.monthlyPackage
        case .lifetime:
            store.lifetimePackage
        }
    }

    private var alertBinding: Binding<StoreAlert?> {
        Binding(
            get: { store.alert },
            set: { store.alert = $0 }
        )
    }

    private func purchaseSelectedPlan() async {
        guard let selectedPackage else {
            store.alert = StoreAlert(title: "Store Unavailable", message: "This ad-free option is not available right now. Please try again later.")
            return
        }
        await store.purchase(selectedPackage)
    }
}

private struct PricingLoadingCard: View {
    let title: String

    var body: some View {
        HStack(spacing: 14) {
            Circle()
                .fill(AppPalette.acid.opacity(0.16))
                .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(AppPalette.mutedIcon.opacity(0.32))
                    .frame(height: 14)
                    .frame(maxWidth: 210)
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(AppPalette.divider.opacity(0.42))
                    .frame(height: 10)
                    .frame(maxWidth: 150)
            }

            Spacer(minLength: 10)

            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(AppPalette.acid.opacity(0.14))
                .frame(width: 86, height: 22)
        }
        .padding(16)
        .background(AppPalette.elevatedBase.opacity(0.56), in: .rect(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(AppPalette.border.opacity(0.54), lineWidth: 1)
        }
        .loadingShimmer()
        .accessibilityLabel(title)
        .accessibilityValue("Loading")
    }
}

private enum AdFreePlan: Hashable {
    case monthly
    case lifetime

    var title: String {
        switch self {
        case .monthly:
            "Memory Cleaner AI Ad-Free Monthly"
        case .lifetime:
            "Memory Cleaner AI Remove Ads Forever"
        }
    }
}
