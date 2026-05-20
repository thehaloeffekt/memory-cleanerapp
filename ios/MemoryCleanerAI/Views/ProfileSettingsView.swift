import SwiftUI

struct ProfileSettingsView: View {
    let viewModel: CleanerViewModel
    let purchaseManager: StoreKitPurchaseManager

    @State private var expandedSectionID: String? = "privacy"
    @State private var isShowingFAQ: Bool = false
    @State private var isShowingAdFreeStore: Bool = false

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 18) {
                profileHero
                appStoreReadinessCard
                storeKitAdFreeSection
                helpFAQSection
                legalSection
                privacyCenterSection
                supportSection
                dataControlsSection
            }
            .padding(.horizontal, horizontalPadding)
            .padding(.top, 10)
            .padding(.bottom, 112)
        }
        .scrollIndicators(.hidden)
        .animation(.snappy(duration: 0.24), value: expandedSectionID)
        .animation(.snappy(duration: 0.24), value: viewModel.access)
        .animation(.snappy(duration: 0.24), value: viewModel.phase)
        .fullScreenCover(isPresented: $isShowingFAQ) {
            FAQView()
        }
        .fullScreenCover(isPresented: $isShowingAdFreeStore) {
            StoreKitAdFreePaywallView(purchaseManager: purchaseManager) {
                isShowingAdFreeStore = false
            }
        }
        .task {
            await purchaseManager.refreshEntitlements()
            await purchaseManager.loadProductsIfNeeded()
        }
    }

    private var profileHero: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(AppPalette.actionGradient)
                        .shadow(color: AppPalette.acid.opacity(0.34), radius: 22, y: 12)
                    Image(systemName: "person.crop.circle.badge.checkmark")
                        .font(.system(size: 34, weight: .black))
                        .foregroundStyle(AppPalette.ink)
                        .symbolEffect(.pulse, value: viewModel.pulseSeed)
                }
                .frame(width: 66, height: 66)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Profile & Settings")
                        .font(.system(size: 42, weight: .black, design: .rounded).width(.compressed))
                        .foregroundStyle(AppPalette.primaryText)
                        .lineLimit(2)
                        .minimumScaleFactor(0.74)
                    Text("No account required. Manage app info, privacy, terms, and photo access in one place.")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineSpacing(2)
                }
            }

            HStack(spacing: 10) {
                trustPill("No login", systemImage: "person.crop.circle.badge.xmark")
                trustPill("On-device", systemImage: "iphone.gen3")
                trustPill("Manual review", systemImage: "checklist.checked")
            }
        }
        .padding(20)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(AppPalette.acid.opacity(0.24))
                .frame(width: 190, height: 190)
                .blur(radius: 42)
                .offset(x: 74, y: -86)
        }
        .memoryCard(cornerRadius: 34)
    }

    private var appStoreReadinessCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("App information", systemImage: "app.badge.checkmark.fill")
                .font(.system(.title3, weight: .black).width(.compressed))
                .foregroundStyle(AppPalette.primaryText)

            infoRow(title: "App name", value: "Memory Cleaner AI", systemImage: "sparkles")
            infoRow(title: "Version", value: appVersionText, systemImage: "number.circle.fill")
            infoRow(title: "Purpose", value: "Helps identify photo cleanup opportunities and review space-saving suggestions.", systemImage: "photo.on.rectangle.angled")
            infoRow(title: "Account requirement", value: "None. The app can be used without registration or login.", systemImage: "person.fill.checkmark")
        }
        .padding(18)
        .memoryCard(cornerRadius: 30)
    }

    private var storeKitAdFreeSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: purchaseManager.isAdFree ? "checkmark.seal.fill" : "crown.fill")
                    .font(.title3.weight(.black))
                    .foregroundStyle(AppPalette.ink)
                    .frame(width: 46, height: 46)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 17, style: .continuous))
                    .shadow(color: AppPalette.acid.opacity(0.22), radius: 14, y: 8)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Ad-Free")
                        .font(.system(.title3, weight: .black).width(.compressed))
                        .foregroundStyle(AppPalette.primaryText)
                    Text(purchaseManager.statusText)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }

            if purchaseManager.isCheckingEntitlements {
                SecureLoadingCardView(title: "Checking Apple purchases", subtitle: "Verifying ad-free access with StoreKit")
            }

            if let statusMessage = purchaseManager.statusMessage {
                storeKitStatusCard(statusMessage)
            }

            VStack(spacing: 10) {
                if purchaseManager.isAdFree {
                    infoRow(title: "Status", value: purchaseManager.entitlementSource == .lifetime ? "Lifetime unlock owned" : "Monthly subscription active", systemImage: "checkmark.circle.fill")
                } else {
                    infoRow(title: "Lifetime", value: "Remove ads forever • \(purchaseManager.lifetimePriceText)", systemImage: "infinity.circle.fill")
                    infoRow(title: "Monthly", value: "Remove ads while active • \(purchaseManager.monthlyPriceText)", systemImage: "calendar.badge.clock")
                }

                Button {
                    isShowingAdFreeStore = true
                } label: {
                    Label(purchaseManager.isAdFree ? "View Ad-Free Options" : "Go Ad-Free", systemImage: "apple.logo")
                        .font(.headline.weight(.black))
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .foregroundStyle(AppPalette.ink)
                        .background(AppPalette.actionGradient, in: .rect(cornerRadius: 26, style: .continuous))
                        .shadow(color: AppPalette.acid.opacity(0.24), radius: 16, y: 8)
                }
                .buttonStyle(PremiumPressButtonStyle())

                Button {
                    Task { await purchaseManager.restorePurchases() }
                } label: {
                    Label(purchaseManager.isRestoring ? "Restoring…" : "Restore Purchases", systemImage: "arrow.clockwise.circle.fill")
                        .font(.caption.weight(.black))
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .foregroundStyle(AppPalette.acid)
                        .premiumGlassControl(cornerRadius: 22)
                }
                .buttonStyle(PremiumPressButtonStyle())
                .disabled(purchaseManager.isRestoring)
            }
        }
        .padding(18)
        .memoryCard(cornerRadius: 30)
    }

    private var helpFAQSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "questionmark.bubble.fill")
                    .font(.title3.weight(.black))
                    .foregroundStyle(AppPalette.ink)
                    .frame(width: 44, height: 44)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 16, style: .continuous))
                    .shadow(color: AppPalette.acid.opacity(0.20), radius: 12, y: 6)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Help & FAQ")
                        .font(.system(.title3, weight: .black).width(.compressed))
                        .foregroundStyle(AppPalette.primaryText)
                    Text("Quick answers about scanning, deleting, compression, permissions, duplicate contacts, and safety.")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }

            Button {
                isShowingFAQ = true
            } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Open FAQ")
                            .font(.headline.weight(.black))
                            .foregroundStyle(AppPalette.primaryText)
                        Text("Search common questions and expand answers in one place.")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(AppPalette.mutedText)
                    }

                    Spacer(minLength: 0)

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppPalette.ink)
                        .frame(width: 34, height: 34)
                        .background(AppPalette.actionGradient, in: .circle)
                        .shadow(color: AppPalette.acid.opacity(0.20), radius: 10, y: 5)
                }
                .padding(14)
                .premiumGlassControl(cornerRadius: 24)
            }
            .buttonStyle(PremiumPressButtonStyle())
        }
        .padding(18)
        .memoryCard(cornerRadius: 30)
    }

    private var legalSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Legal")
                .font(.system(.title3, weight: .black).width(.compressed))
                .foregroundStyle(AppPalette.primaryText)

            expandablePolicy(
                id: "privacy",
                title: "Privacy Policy",
                subtitle: "What data is accessed and how it is handled",
                systemImage: "hand.raised.fill",
                bodyText: privacyPolicyText
            )

            expandablePolicy(
                id: "terms",
                title: "Terms of Service",
                subtitle: "Usage rules, safety notes, and limitations",
                systemImage: "doc.text.fill",
                bodyText: termsText
            )

            expandablePolicy(
                id: "about",
                title: "About Memory Cleaner AI",
                subtitle: "How the cleaner workflow works",
                systemImage: "info.circle.fill",
                bodyText: aboutText
            )
        }
        .padding(18)
        .memoryCard(cornerRadius: 30)
    }

    private var privacyCenterSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Privacy Center")
                .font(.system(.title3, weight: .black).width(.compressed))
                .foregroundStyle(AppPalette.primaryText)

            Text("Manage legal documents, support links, and privacy information for the app.")
                .font(.caption.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 10) {
                privacyActionRow(title: "Privacy Policy", value: "How Memory Cleaner AI handles data", systemImage: "hand.raised.fill", url: privacyPolicyURL)
                privacyActionRow(title: "Terms of Use", value: "App usage terms and safety notes", systemImage: "doc.text.fill", url: termsOfUseURL)
                privacyActionRow(title: "Support", value: "Get help with Memory Cleaner AI", systemImage: "lifepreserver.fill", url: supportURL)
            }
        }
        .padding(18)
        .memoryCard(cornerRadius: 30)
    }

    private var supportSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Support")
                .font(.system(.title3, weight: .black).width(.compressed))
                .foregroundStyle(AppPalette.primaryText)

            infoRow(title: "Contact", value: "Add your support email in App Store Connect before release.", systemImage: "envelope.fill")
            infoRow(title: "Feedback", value: "Use App Store reviews or your support channel for feature requests and bug reports.", systemImage: "bubble.left.and.bubble.right.fill")
            infoRow(title: "Safety", value: "Memory Cleaner AI never deletes photos without a user-confirmed review action.", systemImage: "lock.shield.fill")
        }
        .padding(18)
        .memoryCard(cornerRadius: 30)
    }

    private var dataControlsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Photo access & data controls")
                .font(.system(.title3, weight: .black).width(.compressed))
                .foregroundStyle(AppPalette.primaryText)

            HStack(spacing: 12) {
                Image(systemName: viewModel.access.canRead ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                    .font(.title2.weight(.black))
                    .foregroundStyle(viewModel.access.canRead ? AppPalette.acid : AppPalette.warning)
                    .frame(width: 46, height: 46)
                    .background(AppPalette.elevatedBase.opacity(0.72), in: .rect(cornerRadius: 17, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 17, style: .continuous)
                            .stroke(AppPalette.brightStroke.opacity(0.45), lineWidth: 1)
                    }

                VStack(alignment: .leading, spacing: 4) {
                    Text(viewModel.access.displayTitle)
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                    Text(viewModel.access.displayMessage)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                }

                Spacer()
            }

            if viewModel.isScanning {
                SecureLoadingCardView(title: "Refreshing private scan", subtitle: "Updating photo access and storage signals")
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            Button {
                viewModel.startScanFromUserAction()
            } label: {
                Label(viewModel.access.canRead ? "Refresh private scan" : "Review photo access", systemImage: "arrow.triangle.2.circlepath")
                    .font(.headline.weight(.black))
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .foregroundStyle(AppPalette.ink)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 27, style: .continuous))
                    .overlay(alignment: .topLeading) {
                        RoundedRectangle(cornerRadius: 27, style: .continuous)
                            .fill(AppPalette.primaryText.opacity(0.16))
                            .frame(height: 18)
                            .blur(radius: 8)
                            .padding(.horizontal, 14)
                    }
                    .shadow(color: AppPalette.acid.opacity(0.28), radius: 18, y: 10)
            }
            .buttonStyle(PremiumPressButtonStyle())
            .disabled(viewModel.isScanning)
        }
        .padding(18)
        .memoryCard(cornerRadius: 30)
    }

    private var horizontalPadding: CGFloat {
        UIDevice.current.userInterfaceIdiom == .pad ? 28 : 20
    }

    private var appVersionText: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    private var privacyPolicyURL: URL? {
        URL(string: "https://saltersoftwaresolutions.com/apps/memory-cleaner-ai/privacy")
    }

    private var termsOfUseURL: URL? {
        URL(string: "https://saltersoftwaresolutions.com/apps/memory-cleaner-ai/terms")
    }

    private var supportURL: URL? {
        URL(string: "https://saltersoftwaresolutions.com/apps/memory-cleaner-ai/support")
    }

    private var privacyPolicyText: String {
        """
        Memory Cleaner AI is designed to work without an account. The app may request access to your photo library only so it can estimate storage usage, group likely cleanup opportunities, and present review queues.

        Photos remain in your Apple Photos library. The app does not sell personal information, does not require login credentials, and does not intentionally collect names, email addresses, or account profiles.

        Cleanup decisions are user controlled. Suggestions should be reviewed before removal. You can change photo permissions at any time in the iOS Settings app.
        """
    }

    private var termsText: String {
        """
        By using Memory Cleaner AI, you agree to use the app responsibly and review all cleanup suggestions before confirming any action. The app is provided as a photo-library organization tool and does not guarantee that every suggestion is a duplicate, unwanted, or safe to remove.

        You are responsible for maintaining backups of important photos and videos. Memory Cleaner AI is not liable for user-confirmed deletion decisions, storage estimates, or unavailable system permissions.

        These terms may be updated as the product evolves, including future cloud services or advanced AI cleanup tools.
        """
    }

    private var aboutText: String {
        """
        Memory Cleaner AI helps people recover storage by making photo cleanup easier to review. It focuses on common high-impact categories such as duplicates, screenshots, blurry images, and large videos.

        The current experience is intentionally privacy-first: no account wall, no automatic deletion, and clear explanations before cleanup actions. This screen gives App Store reviewers and users a simple place to understand the app, its permissions, and its policies.
        """
    }

    private func trustPill(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.caption2.weight(.black))
            .lineLimit(1)
            .minimumScaleFactor(0.72)
            .foregroundStyle(AppPalette.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(AppPalette.actionGradient, in: .capsule)
            .overlay { Capsule().stroke(AppPalette.primaryText.opacity(0.24), lineWidth: 1) }
            .shadow(color: AppPalette.acid.opacity(0.18), radius: 10, y: 6)
    }

    private func privacyActionRow(title: String, value: String, systemImage: String, url: URL?) -> some View {
        Button {
            guard let url else { return }
            UIApplication.shared.open(url)
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: systemImage)
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.ink)
                    .frame(width: 40, height: 40)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 15, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                    Text(value)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                Image(systemName: "arrow.up.right")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.acid)
            }
            .padding(14)
            .premiumGlassControl(cornerRadius: 22)
        }
        .buttonStyle(PremiumPressButtonStyle())
    }

    private func storeKitStatusCard(_ statusMessage: StoreKitStatusMessage) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "info.circle.fill")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(width: 40, height: 40)
                .background(AppPalette.elevatedBase.opacity(0.72), in: .circle)

            VStack(alignment: .leading, spacing: 4) {
                Text(statusMessage.title)
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Text(statusMessage.message)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(14)
        .premiumGlassControl(cornerRadius: 22)
    }

    private func infoRow(title: String, value: String, systemImage: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: systemImage)
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 40, height: 40)
                .background(AppPalette.actionGradient, in: .rect(cornerRadius: 15, style: .continuous))
                .shadow(color: AppPalette.acid.opacity(0.18), radius: 10, y: 5)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                Text(value)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppPalette.primaryText.opacity(0.88))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(14)
        .premiumGlassControl(cornerRadius: 22)
    }

    private func expandablePolicy(id: String, title: String, subtitle: String, systemImage: String, bodyText: String) -> some View {
        let isExpanded = expandedSectionID == id

        return VStack(alignment: .leading, spacing: 12) {
            Button {
                withAnimation(.snappy(duration: 0.22)) {
                    expandedSectionID = isExpanded ? nil : id
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: systemImage)
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.ink)
                        .frame(width: 44, height: 44)
                        .background(AppPalette.actionGradient, in: .rect(cornerRadius: 16, style: .continuous))
                        .shadow(color: AppPalette.acid.opacity(0.18), radius: 10, y: 5)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(title)
                            .font(.headline.weight(.black))
                            .foregroundStyle(AppPalette.primaryText)
                        Text(subtitle)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(AppPalette.mutedText)
                    }

                    Spacer()

                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppPalette.acid.opacity(0.86))
                        .frame(width: 32, height: 32)
                        .background(AppPalette.elevatedBase.opacity(0.66), in: .circle)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
            }
            .buttonStyle(PremiumPressButtonStyle())

            if isExpanded {
                Text(bodyText)
                    .font(.footnote.weight(.medium))
                    .lineSpacing(4)
                    .foregroundStyle(AppPalette.primaryText.opacity(0.78))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(14)
                    .background(AppPalette.background.opacity(0.72), in: .rect(cornerRadius: 18, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(AppPalette.brightStroke.opacity(0.30), lineWidth: 1)
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(14)
        .premiumGlassControl(cornerRadius: 24)
    }
}
