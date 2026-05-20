import SwiftUI
import UIKit

struct DashboardView: View {
    let viewModel: CleanerViewModel
    let purchaseManager: StoreKitPurchaseManager
    let isAppFullyOpen: Bool
    let isPaywallPresented: Bool
    let onShowAdFree: () -> Void

    @State private var isAdDelayComplete: Bool = false
    @State private var adDelayTask: Task<Void, Never>?

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 18) {
                heroCard
                permissionStatusSection
                cacheStatusCard

                if viewModel.shouldShowScanResults {
                    quickStats
                    smartNextStepCard
                    cleanupPlanCard
                    scanStatusCard
                    reviewProgressCard
                    storageTrendCard
                    protectedItemsCard
                } else {
                    readyToScanCard
                    scanStatusCard
                }

                safetyCard

                if shouldShowDashboardAd {
                    dashboardAdCard
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
            .padding(.horizontal, horizontalPadding)
            .padding(.top, 8)
            .padding(.bottom, 112)
        }
        .scrollIndicators(.hidden)
        .animation(.snappy(duration: 0.28), value: viewModel.phase)
        .animation(.snappy(duration: 0.24), value: shouldShowDashboardAd)
        .onAppear { scheduleAdReadinessDelayIfNeeded() }
        .onDisappear { cancelAdReadinessDelay() }
        .onChange(of: isDashboardAdEligible) { _, isEligible in
            if isEligible {
                scheduleAdReadinessDelayIfNeeded()
            } else {
                cancelAdReadinessDelay()
            }
        }
    }

    private var heroCard: some View {
        VStack(spacing: 22) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(heroCaption)
                        .font(.caption.weight(.black))
                        .kerning(1.2)
                        .textCase(.uppercase)
                        .foregroundStyle(AppPalette.acid)

                    Text(heroValue)
                        .font(.system(size: 52, weight: .black, design: .rounded).width(.compressed))
                        .foregroundStyle(AppPalette.primaryText)
                        .contentTransition(.numericText())
                        .minimumScaleFactor(0.68)
                        .shadow(color: .black.opacity(0.44), radius: 12, y: 6)

                    Text(viewModel.launchStatusText)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineSpacing(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .contentTransition(.opacity)
                }

                Spacer(minLength: 14)

                ZStack {
                    StorageRingView(
                        progress: viewModel.isScanning ? viewModel.displayScanProgress : viewModel.storageUsageProgress,
                        lineWidth: 12,
                        size: 114,
                        tint: AppPalette.acid
                    )
                    .animation(.smooth(duration: 0.34), value: viewModel.displayScanProgress)

                    Image(systemName: viewModel.phase == .cleaned ? "checkmark.seal.fill" : "wand.and.sparkles")
                        .font(.title2.weight(.black))
                        .foregroundStyle(AppPalette.acid)
                        .symbolEffect(.pulse, value: viewModel.pulseSeed)
                        .shadow(color: AppPalette.acid.opacity(0.56), radius: 12)
                }
            }

            if viewModel.isScanning {
                scanProgressCard
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            Button {
                viewModel.startScanFromUserAction()
            } label: {
                Label(buttonTitle, systemImage: viewModel.isScanning ? "waveform.path.ecg" : "sparkles")
                    .font(.headline.weight(.black))
                    .frame(maxWidth: .infinity)
                    .frame(height: 58)
                    .foregroundStyle(AppPalette.ink)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 29, style: .continuous))
                    .overlay(alignment: .topLeading) {
                        RoundedRectangle(cornerRadius: 29, style: .continuous)
                            .fill(AppPalette.primaryText.opacity(0.18))
                            .frame(height: 20)
                            .blur(radius: 9)
                            .padding(.horizontal, 14)
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 29, style: .continuous)
                            .stroke(AppPalette.primaryText.opacity(0.26), lineWidth: 1)
                    }
                    .shadow(color: AppPalette.acid.opacity(0.34), radius: 24, y: 14)
            }
            .buttonStyle(PremiumPressButtonStyle())
            .disabled(viewModel.isScanning)
            .scaleEffect(viewModel.isScanning ? 0.99 : 1)
        }
        .padding(22)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(AppPalette.acid.opacity(0.24))
                .frame(width: 180, height: 180)
                .blur(radius: 42)
                .offset(x: 58, y: -70)
        }
        .memoryCard(cornerRadius: 38)
    }

    @ViewBuilder
    private var permissionStatusSection: some View {
        if viewModel.needsPhotoPermissionAttention || viewModel.needsContactPermissionAttention {
            VStack(spacing: 12) {
                if viewModel.needsPhotoPermissionAttention {
                    permissionCard(
                        icon: "photo.stack.fill",
                        title: photoPermissionTitle,
                        message: photoPermissionMessage,
                        buttonTitle: photoPermissionButtonTitle,
                        action: handlePhotoPermissionAction
                    )
                }

                if viewModel.needsContactPermissionAttention {
                    permissionCard(
                        icon: "person.2.fill",
                        title: contactPermissionTitle,
                        message: contactPermissionMessage,
                        buttonTitle: contactPermissionButtonTitle,
                        action: handleContactPermissionAction
                    )
                }
            }
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }

    @ViewBuilder
    private var cacheStatusCard: some View {
        if viewModel.isUsingCachedResults && viewModel.isScanning {
            HStack(spacing: 12) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                    .frame(width: 42, height: 42)
                    .background(AppPalette.elevatedBase.opacity(0.72), in: .circle)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Showing cached results")
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                    Text("Refreshing in background. Your current review queue stays available while scan totals update.")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineSpacing(2)
                }
            }
            .padding(16)
            .memoryCard(cornerRadius: 26)
            .transition(.opacity.combined(with: .scale(scale: 0.98)))
        }
    }

    @ViewBuilder
    private var quickStats: some View {
        if viewModel.isScanning {
            SectionLoadingCardView(title: "Refreshing scan totals", rowCount: 0, showsHeader: false, showsMetricPills: true)
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    statPill("Detected", value: viewModel.totalIssueCount.compactCountFormatted, icon: "scope")
                    statPill("Can free", value: viewModel.totalReclaimableMB.storageFormatted, icon: "externaldrive.fill.badge.minus")
                    statPill("Reviewed", value: "\(viewModel.reviewedCount)/\(viewModel.reviewClusters.count)", icon: "checkmark.circle.fill")
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 12)], spacing: 12) {
                    statPill("Detected", value: viewModel.totalIssueCount.compactCountFormatted, icon: "scope")
                    statPill("Can free", value: viewModel.totalReclaimableMB.storageFormatted, icon: "externaldrive.fill.badge.minus")
                    statPill("Reviewed", value: "\(viewModel.reviewedCount)/\(viewModel.reviewClusters.count)", icon: "checkmark.circle.fill")
                }
            }
            .transition(.opacity.combined(with: .scale(scale: 0.98)))
        }
    }

    private var smartNextStepCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            commandCenterHeader(
                icon: "sparkles.rectangle.stack.fill",
                title: "Best Next Action",
                subtitle: smartNextStepMessage
            )

            Button {
                openRecommendedReview()
            } label: {
                Label("Review Now", systemImage: "arrow.right.circle.fill")
                    .font(.headline.weight(.black))
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .foregroundStyle(AppPalette.ink)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 26, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .stroke(AppPalette.primaryText.opacity(0.22), lineWidth: 1)
                    }
                    .shadow(color: AppPalette.acid.opacity(0.28), radius: 18, y: 10)
            }
            .buttonStyle(PremiumPressButtonStyle())
        }
        .padding(18)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(AppPalette.acid.opacity(0.18))
                .frame(width: 130, height: 130)
                .blur(radius: 30)
                .offset(x: 48, y: -52)
        }
        .memoryCard(cornerRadius: 30)
    }

    @ViewBuilder
    private var cleanupPlanCard: some View {
        if viewModel.hasCompletedScanResults && !viewModel.isScanning {
            VStack(alignment: .leading, spacing: 16) {
                commandCenterHeader(
                    icon: "list.bullet.clipboard.fill",
                    title: "Cleanup Plan",
                    subtitle: cleanupPlanSummary
                )

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 10)], spacing: 10) {
                    planStepPill(index: "1", title: "Review", detail: cleanupPlanPrimaryStep)
                    planStepPill(index: "2", title: "Confirm", detail: "Approve each item manually")
                    planStepPill(index: "3", title: "Free Space", detail: cleanupPlanFinalStep)
                }

                Button {
                    openRecommendedReview()
                } label: {
                    dashboardSecondaryActionLabel(title: "Start Best Category", icon: "sparkles.rectangle.stack.fill")
                }
                .buttonStyle(PremiumPressButtonStyle())
            }
            .padding(18)
            .background(alignment: .bottomTrailing) {
                Circle()
                    .fill(AppPalette.acid.opacity(0.14))
                    .frame(width: 132, height: 132)
                    .blur(radius: 32)
                    .offset(x: 50, y: 54)
            }
            .memoryCard(cornerRadius: 30)
            .transition(.opacity.combined(with: .scale(scale: 0.985)))
        }
    }

    private var readyToScanCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            commandCenterHeader(
                icon: "sparkles",
                title: "Ready to scan your library?",
                subtitle: "Memory Cleaner AI will review photos, videos, screenshots, and contacts only after you start."
            )

            VStack(alignment: .leading, spacing: 10) {
                readinessLine(icon: "photo.stack.fill", text: "Find exact duplicates, similar shots, screenshots, and blurry photos")
                readinessLine(icon: "play.rectangle.fill", text: "Detect large videos and estimate safe compression savings")
                readinessLine(icon: "person.2.fill", text: "Check contacts for duplicate groups only when you scan")
            }
        }
        .padding(18)
        .memoryCard(cornerRadius: 30)
    }

    private var scanStatusCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            commandCenterHeader(
                icon: viewModel.isScanning ? "waveform.path.ecg" : "checkmark.seal.fill",
                title: "Last Scan",
                subtitle: lastScanSummary
            )

            VStack(spacing: 10) {
                statusLine(label: "Last scanned", value: lastScannedText)
                statusLine(label: "Library", value: libraryConnectionText)
                statusLine(label: "Status", value: viewModel.isScanning ? "Scanning…" : scanFreshnessText)
                if viewModel.isScanning {
                    statusLine(label: "Now", value: viewModel.displayScanProgressDetail)
                    AnimatedScanLineView(height: 7)
                }
            }

            Button {
                viewModel.startScanFromUserAction()
            } label: {
                dashboardActionLabel(title: scanStatusButtonTitle, icon: viewModel.isScanning ? "waveform.path.ecg" : (viewModel.hasCompletedScanResults ? "arrow.clockwise.circle.fill" : "sparkles"))
            }
            .buttonStyle(PremiumPressButtonStyle())
            .disabled(viewModel.isScanning)
        }
        .padding(18)
        .memoryCard(cornerRadius: 30)
    }

    private var reviewProgressCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            commandCenterHeader(
                icon: "checklist.checked",
                title: "Review Progress",
                subtitle: reviewProgressSummary
            )

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    compactMetricPill(title: "Categories", value: "\(viewModel.reviewedCount)/\(max(viewModel.reviewClusters.count, 1))")
                    compactMetricPill(title: "Waiting", value: viewModel.totalIssueCount.compactCountFormatted)
                    compactMetricPill(title: "Reviewed", value: reviewedItemsCount.compactCountFormatted)
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 10)], spacing: 10) {
                    compactMetricPill(title: "Categories", value: "\(viewModel.reviewedCount)/\(max(viewModel.reviewClusters.count, 1))")
                    compactMetricPill(title: "Waiting", value: viewModel.totalIssueCount.compactCountFormatted)
                    compactMetricPill(title: "Reviewed", value: reviewedItemsCount.compactCountFormatted)
                }
            }

            Button {
                continueReview()
            } label: {
                dashboardActionLabel(title: "Continue Review", icon: "arrow.right.circle.fill")
            }
            .buttonStyle(PremiumPressButtonStyle())
        }
        .padding(18)
        .memoryCard(cornerRadius: 30)
    }

    private var storageTrendCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            commandCenterHeader(
                icon: storageTrendIcon,
                title: "Storage Trend",
                subtitle: storageTrendSummary
            )

            Button {
                withAnimation(.snappy) {
                    viewModel.selectTab(.insights)
                }
            } label: {
                dashboardSecondaryActionLabel(title: "View Insights", icon: "chart.line.uptrend.xyaxis")
            }
            .buttonStyle(PremiumPressButtonStyle())
        }
        .padding(18)
        .memoryCard(cornerRadius: 30)
    }

    private var protectedItemsCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            commandCenterHeader(
                icon: "shield.checkered",
                title: "Protected Items",
                subtitle: protectedItemsSummary
            )

            Button {
                withAnimation(.snappy) {
                    viewModel.selectTab(.protect)
                }
            } label: {
                dashboardSecondaryActionLabel(title: "View Protection", icon: "lock.shield.fill")
            }
            .buttonStyle(PremiumPressButtonStyle())
        }
        .padding(18)
        .memoryCard(cornerRadius: 30)
    }

    private var safetyCard: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                .font(.title3.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 48, height: 48)
                .background(AppPalette.actionGradient, in: .rect(cornerRadius: 17, style: .continuous))
                .shadow(color: AppPalette.acid.opacity(0.24), radius: 14, y: 8)

            VStack(alignment: .leading, spacing: 5) {
                Text("Safe Review Only")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Text("Nothing is deleted automatically. Memory Cleaner AI only prepares cleanup recommendations. You review and confirm everything before anything is removed.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineSpacing(2)
            }
        }
        .padding(18)
        .memoryCard(cornerRadius: 30)
    }

    private var dashboardAdCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                Text("Sponsored")
                    .font(.caption2.weight(.black))
                    .textCase(.uppercase)
                    .kerning(0.9)
                    .foregroundStyle(AppPalette.acid)
                Spacer(minLength: 0)
                Button(action: onShowAdFree) {
                    Text("Go Ad-Free")
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppPalette.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(AppPalette.actionGradient, in: .capsule)
                }
                .buttonStyle(PremiumPressButtonStyle())
            }

            SafeAdMobBannerView()
                .frame(maxWidth: .infinity)
                .clipShape(.rect(cornerRadius: 22, style: .continuous))
        }
        .padding(14)
        .background(AppPalette.elevatedBase.opacity(0.72), in: .rect(cornerRadius: 28, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(AppPalette.border.opacity(0.58), lineWidth: 1)
        }
    }

    private var scanProgressCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("Scanning Your Library")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.primaryText.opacity(0.86))
                Spacer()
                Text(viewModel.displayScanProgress.formatted(.percent.precision(.fractionLength(0))))
                    .font(.caption.weight(.black))
                    .monospacedDigit()
                    .foregroundStyle(AppPalette.acid)
                    .contentTransition(.numericText())
            }
            AnimatedScanLineView(height: 8)
            Text(viewModel.displayScanProgressDetail)
                .font(.caption2.weight(.black))
                .foregroundStyle(AppPalette.mutedText)
                .lineLimit(2)
                .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
                .contentTransition(.opacity)
        }
        .padding(13)
        .premiumGlassControl(cornerRadius: 20)
        .loadingShimmer(isActive: viewModel.isScanWarmupActive)
        .animation(.smooth(duration: 0.26), value: viewModel.displayScanProgressDetail)
        .animation(.smooth(duration: 0.30), value: viewModel.displayScanProgress)
    }

    private var privacyNote: some View {
        HStack(spacing: 12) {
            Image(systemName: "lock.doc.fill")
                .font(.title2.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 46, height: 46)
                .background(AppPalette.actionGradient, in: .circle)
                .shadow(color: AppPalette.acid.opacity(0.30), radius: 16, y: 8)

            VStack(alignment: .leading, spacing: 3) {
                Text("On-device review")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Text("Photos stay in your library. Memory Cleaner AI only prepares safe review queues.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
            }
        }
        .padding(16)
        .memoryCard(cornerRadius: 26)
    }

    private var photoPermissionTitle: String {
        switch viewModel.access {
        case .limited:
            "Limited Photo Access"
        case .denied, .restricted:
            "Photo Access Needed"
        case .notDetermined:
            "Photo Access Needed"
        case .authorized, .unknown:
            viewModel.access.displayTitle
        }
    }

    private var photoPermissionMessage: String {
        switch viewModel.access {
        case .limited:
            "Memory Cleaner AI can only scan the photos and videos you selected. Grant full access to scan your entire photo library."
        case .denied, .restricted:
            "Memory Cleaner AI needs photo access to scan for duplicates, similar photos, screenshots, blurry photos, and large videos."
        case .notDetermined:
            "Grant Photos access to scan your photos and videos. Nothing is deleted automatically."
        case .authorized, .unknown:
            viewModel.access.displayMessage
        }
    }

    private var photoPermissionButtonTitle: String {
        switch viewModel.access {
        case .limited:
            "Update Photo Access"
        case .notDetermined:
            "Grant Access"
        default:
            "Open Settings"
        }
    }

    private var contactPermissionTitle: String {
        switch viewModel.contactAccess {
        case .denied, .restricted:
            "Contacts Access Needed"
        case .notDetermined:
            "Contacts Access Needed"
        case .limited, .authorized, .unknown:
            viewModel.contactAccess.displayTitle
        }
    }

    private var contactPermissionMessage: String {
        switch viewModel.contactAccess {
        case .denied, .restricted:
            "Memory Cleaner AI needs contacts access to find duplicate contacts."
        case .notDetermined:
            "Grant Contacts access to find duplicate contacts and prepare safe merge recommendations."
        case .limited, .authorized, .unknown:
            viewModel.contactAccess.displayMessage
        }
    }

    private var contactPermissionButtonTitle: String {
        viewModel.contactAccess == .notDetermined ? "Grant Access" : "Open Settings"
    }

    private var heroValue: String {
        if viewModel.isScanning {
            return viewModel.displayScanProgress.formatted(.percent.precision(.fractionLength(0)))
        }
        if !viewModel.hasCompletedScanResults {
            return "Ready"
        }
        if viewModel.phase == .cleaned {
            return viewModel.cleanedMB.storageFormatted
        }
        return viewModel.totalReclaimableMB.storageFormatted
    }

    private var heroCaption: String {
        if viewModel.isScanning { return "Scanning your memories" }
        if viewModel.phase == .cleaned { return "Cleaned safely" }
        if !viewModel.hasCompletedScanResults { return "Manual scan" }
        return "Potential space to reclaim"
    }

    private var horizontalPadding: CGFloat {
        UIDevice.current.userInterfaceIdiom == .pad ? 28 : 20
    }

    private var isDashboardAdEligible: Bool {
        isAppFullyOpen &&
        !isPaywallPresented &&
        viewModel.selectedTab == .clean &&
        !viewModel.isScanning &&
        purchaseManager.canShowAds
    }

    private var shouldShowDashboardAd: Bool {
        isDashboardAdEligible && isAdDelayComplete
    }

    private var buttonTitle: String {
        if viewModel.isScanning { return "Scanning..." }
        if viewModel.phase == .cleaned { return "Rescan Library" }
        if viewModel.hasCompletedScanResults { return "Scan Again" }
        return "Start Scan"
    }

    private var recommendedCluster: CleanerCluster? {
        viewModel.reviewClusters
            .filter { !viewModel.reviewedClusterIDs.contains($0.id) }
            .filter { $0.itemCount > 0 || $0.reclaimableMB > 0 || $0.kind == .contacts }
            .max { lhs, rhs in
                recommendationScore(for: lhs) < recommendationScore(for: rhs)
            }
    }

    private var smartNextStepMessage: String {
        guard !viewModel.isScanning else {
            return "Scanning in background. Review will be ready as recommendations finish."
        }
        guard viewModel.hasCompletedScanResults else {
            return "Start a scan when you are ready. No photo, video, or contact review runs automatically on launch."
        }
        guard let recommendedCluster else {
            return "Your scan results are ready. Open Review anytime to inspect every recommendation."
        }

        switch recommendedCluster.kind {
        case .duplicates:
            return "Review Exact Duplicates first — this is the safest cleanup opportunity."
        case .similar:
            return "Review Similar Photos first — this has your highest potential savings."
        case .selfies:
            return "Review Selfies — manually choose only the selfies you no longer want."
        case .livePhotos:
            return "Review Live Photos — inspect space-heavy moments before deleting anything."
        case .screenRecordings:
            return "Review Screen Recordings — choose recordings to compress one by one."
        case .bursts:
            return "Review Bursts — select only the extra burst frames you do not need."
        case .screenshots:
            return "Review Screenshot Pileup first — old captures and confirmations are ready to inspect."
        case .animated:
            return "Review Animated images — manually pick GIFs or animated files to remove."
        case .rawPhotos:
            return "Review RAW Photos — inspect large originals before deleting anything."
        case .blurry:
            return "Review Blurry Photos first — low-quality shots are queued for manual approval."
        case .videos:
            return "Review Large Videos first — this is the biggest storage win available now."
        case .proResVideos:
            return "Review ProRes Videos — high-quality clips can hold major savings."
        case .allVideos:
            return "Review All Videos — scroll every video and select only what you want to compress."
        case .compressedVideos:
            return "Review Compressed by App — compare compressed copies and original video status."
        case .contacts:
            return "Review Duplicate Contacts — no storage impact, but it can organize your phone quickly."
        }
    }

    private var lastScanSummary: String {
        if viewModel.isScanning { return "Scanning started by you. Keep using the app while recommendations update." }
        if viewModel.isUsingCachedResults { return "Cached recommendations loaded from your previous scan." }
        if viewModel.lastScanDate == nil { return "No scan has run yet. Start one when you are ready." }
        return "Recommendations are ready."
    }

    private var cleanupPlanSummary: String {
        guard let recommendedCluster else {
            return "Your scan is ready. Work through categories at your pace — no automatic cleanup happens."
        }
        return "Best starting point: \(displayTitle(for: recommendedCluster.kind)). The plan keeps every cleanup decision manual and reversible when Photos supports Recently Deleted."
    }

    private var cleanupPlanPrimaryStep: String {
        guard let recommendedCluster else { return "Pick any review category" }
        return displayTitle(for: recommendedCluster.kind)
    }

    private var cleanupPlanFinalStep: String {
        let reclaimable = viewModel.totalReclaimableMB
        guard reclaimable > 0 else { return "Keep your library organized" }
        return "Up to \(reclaimable.storageFormatted) available"
    }

    private func displayTitle(for kind: ClusterKind) -> String {
        switch kind {
        case .duplicates:
            return "Exact Duplicates"
        case .similar:
            return "Similar Photos"
        case .selfies:
            return "Selfies"
        case .livePhotos:
            return "Live Photos"
        case .screenRecordings:
            return "Screen Recordings"
        case .bursts:
            return "Bursts"
        case .screenshots:
            return "Screenshots"
        case .animated:
            return "Animated"
        case .rawPhotos:
            return "RAW Photos"
        case .blurry:
            return "Blurry Photos"
        case .videos:
            return "Large Videos"
        case .proResVideos:
            return "ProRes Videos"
        case .allVideos:
            return "All Videos"
        case .compressedVideos:
            return "Compressed by App"
        case .contacts:
            return "Duplicate Contacts"
        }
    }

    private var lastScannedText: String {
        guard let lastScanDate = viewModel.lastScanDate else { return "Not yet scanned" }
        return lastScanDate.formatted(.relative(presentation: .named)) + " at " + lastScanDate.formatted(date: .omitted, time: .shortened)
    }

    private var libraryConnectionText: String {
        switch (viewModel.access.canRead, viewModel.contactAccess.canRead, viewModel.access) {
        case (true, true, .authorized):
            return "Photos, videos, and contacts connected"
        case (true, true, .limited):
            return "Limited photo access, contacts connected"
        case (true, false, .limited):
            return "Limited photo access"
        case (true, false, _):
            return "Photos and videos connected"
        case (false, true, _):
            return "Contacts connected"
        default:
            return "Permissions needed"
        }
    }

    private var scanFreshnessText: String {
        guard let lastScanDate = viewModel.lastScanDate else { return "Not scanned yet" }
        let ageInHours = Date().timeIntervalSince(lastScanDate) / 3600
        if ageInHours < 24 { return "Current" }
        if ageInHours < 72 { return "Scan again soon" }
        return "Refresh recommended"
    }

    private var reviewProgressSummary: String {
        guard viewModel.hasCompletedScanResults else {
            return "Review categories will appear after your first manual scan."
        }
        let totalCategories = max(viewModel.reviewClusters.count, 1)
        if viewModel.reviewedCount >= totalCategories {
            return "All review categories are complete. Scan again anytime for fresh recommendations."
        }
        let remainingCount = max(0, viewModel.totalIssueCount)
        return "\(viewModel.reviewedCount) of \(totalCategories) categories reviewed. \(remainingCount.compactCountFormatted) items are still waiting for your decision."
    }

    private var reviewedItemsCount: Int {
        viewModel.reviewClusters
            .filter { viewModel.reviewedClusterIDs.contains($0.id) }
            .reduce(0) { partialResult, cluster in
                partialResult + cluster.itemCount
            }
    }

    private var storageTrendSummary: String {
        if viewModel.isScanning {
            return "Manual scan in progress. Trend will update when the scan finishes."
        }
        guard viewModel.hasCompletedScanResults else {
            return "Track changes after your first scan. Memory Cleaner AI will show whether reclaimable space is growing or shrinking."
        }
        if viewModel.cleanedMB > 0 {
            return "-\(viewModel.cleanedMB.storageFormatted) since your last cleanup. Your cleanup progress is improving."
        }
        guard let previousReclaimableMB = viewModel.previousReclaimableMB else {
            return "Track changes after your next scan. Memory Cleaner AI will show whether reclaimable space is growing or shrinking."
        }
        let delta = viewModel.totalReclaimableMB - previousReclaimableMB
        if delta > 0 {
            return "+\(delta.storageFormatted) since last scan. New photos or videos may need review."
        }
        if delta < 0 {
            return "-\(abs(delta).storageFormatted) since last scan. Your storage pressure is improving."
        }
        return "No major change since the last scan."
    }

    private var storageTrendIcon: String {
        if viewModel.cleanedMB > 0 { return "chart.line.downtrend.xyaxis" }
        guard let previousReclaimableMB = viewModel.previousReclaimableMB else { return "chart.line.uptrend.xyaxis" }
        return viewModel.totalReclaimableMB > previousReclaimableMB ? "chart.line.uptrend.xyaxis" : "chart.line.downtrend.xyaxis"
    }

    private var protectedItemsSummary: String {
        let count = protectedItemsCount
        if count > 0 {
            return "\(count.compactCountFormatted) favorites, keepers, or protected items are skipped from automatic deletion recommendations."
        }
        return "Favorites and private items are protected by default. Contacts are never merged without your confirmation."
    }

    private var protectedItemsCount: Int {
        let protectedPhotoTileIDs = viewModel.clusters.flatMap { cluster in
            cluster.tiles + cluster.photoGroups.flatMap(\.tiles)
        }
            .filter { $0.isFavorite || $0.isKeeper }
            .map(\.id)
        let protectedVideoIDs = viewModel.clusters
            .flatMap(\.videoGroups)
            .flatMap(\.videos)
            .filter { $0.isProtected || $0.isFavorite }
            .map(\.id)
        let protectedContactIDs = viewModel.clusters
            .flatMap(\.contactGroups)
            .flatMap(\.contacts)
            .filter(\.isProtected)
            .map(\.id)
        return Set(protectedPhotoTileIDs + protectedVideoIDs + protectedContactIDs).count
    }

    private func commandCenterHeader(icon: String, title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title3.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 48, height: 48)
                .background(AppPalette.actionGradient, in: .rect(cornerRadius: 17, style: .continuous))
                .shadow(color: AppPalette.acid.opacity(0.24), radius: 14, y: 8)

            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Text(subtitle)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineSpacing(2)
            }
            Spacer(minLength: 0)
        }
    }

    private var scanStatusButtonTitle: String {
        if viewModel.isScanning { return "Scanning…" }
        return viewModel.hasCompletedScanResults ? "Scan Again" : "Start Scan"
    }

    private func readinessLine(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(width: 24, height: 24)
                .background(AppPalette.elevatedBase.opacity(0.72), in: .circle)
            Text(text)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppPalette.secondaryText)
                .lineSpacing(2)
            Spacer(minLength: 0)
        }
    }

    private func statusLine(label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(label)
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.mutedText)
            Spacer(minLength: 12)
            Text(value)
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.primaryText)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .background(AppPalette.elevatedBase.opacity(0.58), in: .rect(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(AppPalette.border.opacity(0.48), lineWidth: 1)
        }
    }

    private func planStepPill(index: String, title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(index)
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 28, height: 28)
                .background(AppPalette.actionGradient, in: .circle)
                .shadow(color: AppPalette.acid.opacity(0.18), radius: 8, y: 4)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Text(detail)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineLimit(2)
                    .minimumScaleFactor(0.78)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
        .padding(12)
        .background(AppPalette.elevatedBase.opacity(0.58), in: .rect(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(AppPalette.border.opacity(0.48), lineWidth: 1)
        }
    }

    private func compactMetricPill(title: String, value: String) -> some View {
        VStack(spacing: 5) {
            Text(value)
                .font(.system(.headline, weight: .black).width(.condensed))
                .foregroundStyle(AppPalette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            Text(title)
                .font(.caption2.weight(.black))
                .foregroundStyle(AppPalette.mutedText)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 11)
        .padding(.horizontal, 8)
        .background(AppPalette.elevatedBase.opacity(0.58), in: .rect(cornerRadius: 17, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .stroke(AppPalette.border.opacity(0.48), lineWidth: 1)
        }
    }

    private func dashboardActionLabel(title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.headline.weight(.black))
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .foregroundStyle(AppPalette.ink)
            .background(AppPalette.actionGradient, in: .rect(cornerRadius: 25, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 25, style: .continuous)
                    .stroke(AppPalette.primaryText.opacity(0.22), lineWidth: 1)
            }
            .shadow(color: AppPalette.acid.opacity(0.22), radius: 16, y: 8)
    }

    private func dashboardSecondaryActionLabel(title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.caption.weight(.black))
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .foregroundStyle(AppPalette.acid)
            .premiumGlassControl(cornerRadius: 22)
    }

    private func recommendationScore(for cluster: CleanerCluster) -> Double {
        let safetyBoost: Double
        switch cluster.kind {
        case .duplicates:
            safetyBoost = 1_400
        case .videos:
            safetyBoost = 1_200
        case .screenRecordings, .proResVideos, .allVideos:
            safetyBoost = 1_050
        case .compressedVideos:
            safetyBoost = cluster.itemCount > 0 ? 900 : 0
        case .similar:
            safetyBoost = 1_000
        case .selfies, .livePhotos, .bursts, .animated, .rawPhotos:
            safetyBoost = 820
        case .screenshots:
            safetyBoost = 760
        case .blurry:
            safetyBoost = 680
        case .contacts:
            safetyBoost = cluster.itemCount > 0 ? 520 : 0
        }

        return safetyBoost + (Double(cluster.reclaimableMB) * 0.35) + (Double(cluster.itemCount) * 0.8) + (cluster.confidence * 220)
    }

    private func scheduleAdReadinessDelayIfNeeded() {
        guard isDashboardAdEligible else {
            cancelAdReadinessDelay()
            return
        }
        guard adDelayTask == nil, !isAdDelayComplete else { return }

        adDelayTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled, isDashboardAdEligible else { return }
            isAdDelayComplete = true
            adDelayTask = nil
        }
    }

    private func cancelAdReadinessDelay() {
        adDelayTask?.cancel()
        adDelayTask = nil
        if isAdDelayComplete {
            isAdDelayComplete = false
        }
    }

    private func openRecommendedReview() {
        if viewModel.isScanning || recommendedCluster == nil {
            withAnimation(.snappy) {
                viewModel.selectTab(.review)
            }
            return
        }

        guard let recommendedCluster else { return }
        viewModel.openReview(recommendedCluster)
    }

    private func continueReview() {
        if let recommendedCluster, !viewModel.isScanning {
            viewModel.openReview(recommendedCluster)
            return
        }
        withAnimation(.snappy) {
            viewModel.selectTab(.review)
        }
    }

    private func handlePermissionsQuickAction() {
        if viewModel.access == .notDetermined || viewModel.contactAccess == .notDetermined {
            Task { await viewModel.requestStartupPermissions() }
            return
        }
        openSettings()
    }

    private func permissionCard(icon: String, title: String, message: String, buttonTitle: String, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: icon)
                    .font(.title3.weight(.black))
                    .foregroundStyle(AppPalette.ink)
                    .frame(width: 44, height: 44)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 16, style: .continuous))
                    .shadow(color: AppPalette.acid.opacity(0.22), radius: 14, y: 8)

                VStack(alignment: .leading, spacing: 5) {
                    Text(title)
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                    Text(message)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineSpacing(2)
                }
            }

            Button(action: action) {
                Text(buttonTitle)
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .premiumGlassControl(cornerRadius: 22)
            }
            .buttonStyle(PremiumPressButtonStyle())
        }
        .padding(16)
        .memoryCard(cornerRadius: 28)
    }

    private func handlePhotoPermissionAction() {
        if viewModel.access == .notDetermined {
            Task { await viewModel.requestPhotoAccessOnly() }
            return
        }
        openSettings()
    }

    private func handleContactPermissionAction() {
        if viewModel.contactAccess == .notDetermined {
            Task { await viewModel.requestContactAccessOnly() }
            return
        }
        openSettings()
    }

    private func openSettings() {
        guard let settingsURL = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(settingsURL)
    }

    private func statPill(_ title: String, value: String, icon: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(width: 36, height: 36)
                .background(AppPalette.elevatedBase.opacity(0.72), in: .circle)
                .overlay { Circle().stroke(AppPalette.brightStroke.opacity(0.55), lineWidth: 1) }
            Text(value)
                .font(.system(.headline, weight: .black).width(.condensed))
                .foregroundStyle(AppPalette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(title)
                .font(.caption2.weight(.black))
                .foregroundStyle(AppPalette.mutedText)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .memoryCard(cornerRadius: 24)
    }
}
