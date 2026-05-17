import SwiftUI

struct ProfileSettingsView: View {
    let viewModel: CleanerViewModel

    @State private var expandedSectionID: String? = "privacy"

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 18) {
                profileHero
                appStoreReadinessCard
                legalSection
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
    }

    private var profileHero: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 14) {
                ZStack {
                    Circle()
                        .fill(AppPalette.electricMint.opacity(0.16))
                        .frame(width: 64, height: 64)
                    Image(systemName: "person.crop.circle.badge.checkmark")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(AppPalette.electricMint)
                        .symbolEffect(.pulse, value: viewModel.pulseSeed)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Profile & Settings")
                        .font(.largeTitle.weight(.black))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .minimumScaleFactor(0.78)
                    Text("No account required. Manage app info, privacy, terms, and photo access in one place.")
                        .font(.subheadline)
                        .foregroundStyle(AppPalette.mutedText)
                }
            }

            HStack(spacing: 10) {
                trustPill("No login", systemImage: "person.crop.circle.badge.xmark")
                trustPill("On-device", systemImage: "iphone.gen3")
                trustPill("Manual review", systemImage: "checklist.checked")
            }
        }
        .padding(20)
        .memoryCard(cornerRadius: 32)
    }

    private var appStoreReadinessCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("App information", systemImage: "app.badge.checkmark.fill")
                .font(.title3.weight(.black))
                .foregroundStyle(.white)

            infoRow(title: "App name", value: "Memory Cleaner AI", systemImage: "sparkles")
            infoRow(title: "Version", value: appVersionText, systemImage: "number.circle.fill")
            infoRow(title: "Purpose", value: "Helps identify photo cleanup opportunities and review space-saving suggestions.", systemImage: "photo.on.rectangle.angled")
            infoRow(title: "Account requirement", value: "None. The app can be used without registration or login.", systemImage: "person.fill.checkmark")
        }
        .padding(18)
        .memoryCard(cornerRadius: 28)
    }

    private var legalSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Legal")
                .font(.title3.weight(.black))
                .foregroundStyle(.white)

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
        .memoryCard(cornerRadius: 28)
    }

    private var supportSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Support")
                .font(.title3.weight(.black))
                .foregroundStyle(.white)

            infoRow(title: "Contact", value: "Add your support email in App Store Connect before release.", systemImage: "envelope.fill")
            infoRow(title: "Feedback", value: "Use App Store reviews or your support channel for feature requests and bug reports.", systemImage: "bubble.left.and.bubble.right.fill")
            infoRow(title: "Safety", value: "Memory Cleaner AI never deletes photos without a user-confirmed review action.", systemImage: "lock.shield.fill")
        }
        .padding(18)
        .memoryCard(cornerRadius: 28)
    }

    private var dataControlsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Photo access & data controls")
                .font(.title3.weight(.black))
                .foregroundStyle(.white)

            HStack(spacing: 12) {
                Image(systemName: viewModel.access.canRead ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(viewModel.access.canRead ? AppPalette.acid : .orange)
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.08), in: .rect(cornerRadius: 16, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text(viewModel.access.displayTitle)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                    Text(viewModel.access.displayMessage)
                        .font(.caption)
                        .foregroundStyle(AppPalette.mutedText)
                }

                Spacer()
            }

            Button {
                Task { await viewModel.startSmartScan() }
            } label: {
                Label(viewModel.access.canRead ? "Refresh private scan" : "Review photo access", systemImage: "arrow.triangle.2.circlepath")
                    .font(.headline.weight(.black))
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppPalette.electricMint)
            .foregroundStyle(AppPalette.ink)
            .disabled(viewModel.isScanning)
        }
        .padding(18)
        .memoryCard(cornerRadius: 28)
    }

    private var horizontalPadding: CGFloat {
        UIDevice.current.userInterfaceIdiom == .pad ? 28 : 20
    }

    private var appVersionText: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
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

        These terms may be updated as the product evolves, including future subscription features, cloud services, or advanced AI cleanup tools.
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
            .background(AppPalette.electricMint, in: .capsule)
    }

    private func infoRow(title: String, value: String, systemImage: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: systemImage)
                .font(.headline.weight(.bold))
                .foregroundStyle(AppPalette.electricMint)
                .frame(width: 38, height: 38)
                .background(.white.opacity(0.08), in: .rect(cornerRadius: 14, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.electricMint)
                Text(value)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.86))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(14)
        .background(.white.opacity(0.06), in: .rect(cornerRadius: 22, style: .continuous))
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
                        .font(.headline.weight(.bold))
                        .foregroundStyle(AppPalette.electricMint)
                        .frame(width: 42, height: 42)
                        .background(.white.opacity(0.08), in: .rect(cornerRadius: 14, style: .continuous))

                    VStack(alignment: .leading, spacing: 3) {
                        Text(title)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.white)
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(AppPalette.mutedText)
                    }

                    Spacer()

                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.black))
                        .foregroundStyle(.white.opacity(0.70))
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
            }
            .buttonStyle(.plain)

            if isExpanded {
                Text(bodyText)
                    .font(.footnote)
                    .lineSpacing(4)
                    .foregroundStyle(.white.opacity(0.76))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(14)
                    .background(.black.opacity(0.16), in: .rect(cornerRadius: 18, style: .continuous))
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(14)
        .background(.white.opacity(0.06), in: .rect(cornerRadius: 22, style: .continuous))
    }
}
