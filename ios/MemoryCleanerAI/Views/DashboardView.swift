import SwiftUI
import UIKit

struct DashboardView: View {
    let viewModel: CleanerViewModel

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 18) {
                heroCard
                permissionStatusSection
                cacheStatusCard
                quickStats
                smartNextStepCard
                scanStatusCard
                safetyCard
                storageHealthCard
                refreshInsightCard
                quickActionsRow
            }
            .padding(.horizontal, horizontalPadding)
            .padding(.top, 8)
            .padding(.bottom, 112)
        }
        .scrollIndicators(.hidden)
        .animation(.snappy(duration: 0.28), value: viewModel.phase)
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
                }

                Spacer(minLength: 14)

                ZStack {
                    StorageRingView(
                        progress: viewModel.isScanning ? viewModel.scanProgress : viewModel.storageUsageProgress,
                        lineWidth: 12,
                        size: 114,
                        tint: AppPalette.acid
                    )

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
                Task { await viewModel.startSmartScan() }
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
        .overlay(alignment: .topLeading) {
            Image(systemName: "sparkles")
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.acid.opacity(0.70))
                .padding(16)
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
                    statPill("Reviewed", value: "\(viewModel.reviewedCount)/\(viewModel.clusters.count)", icon: "checkmark.circle.fill")
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 12)], spacing: 12) {
                    statPill("Detected", value: viewModel.totalIssueCount.compactCountFormatted, icon: "scope")
                    statPill("Can free", value: viewModel.totalReclaimableMB.storageFormatted, icon: "externaldrive.fill.badge.minus")
                    statPill("Reviewed", value: "\(viewModel.reviewedCount)/\(viewModel.clusters.count)", icon: "checkmark.circle.fill")
                }
            }
            .transition(.opacity.combined(with: .scale(scale: 0.98)))
        }
    }

    private var smartNextStepCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            commandCenterHeader(
                icon: "sparkles.rectangle.stack.fill",
                title: "Smart Next Step",
                subtitle: smartNextStepMessage
            )

            Button {
                openRecommendedReview()
            } label: {
                Label(smartNextStepButtonTitle, systemImage: "arrow.right.circle.fill")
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

    private var scanStatusCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            commandCenterHeader(
                icon: viewModel.isScanning ? "waveform.path.ecg" : "checkmark.seal.fill",
                title: "Scan Status",
                subtitle: scanStatusSummary
            )

            VStack(spacing: 10) {
                statusLine(label: "Last scanned", value: lastScannedText)
                statusLine(label: "Library", value: libraryConnectionText)
                statusLine(label: "Status", value: viewModel.isScanning ? "Scanning in background" : "Recommendations ready")
                if viewModel.isScanning {
                    statusLine(label: "Now", value: viewModel.scanProgressDetail)
                    AnimatedScanLineView(height: 7)
                }
            }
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

    private var storageHealthCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: storageHealthIcon)
                    .font(.title3.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                    .frame(width: 46, height: 46)
                    .background(AppPalette.elevatedBase.opacity(0.76), in: .rect(cornerRadius: 16, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(AppPalette.brightStroke.opacity(0.65), lineWidth: 1)
                    }

                VStack(alignment: .leading, spacing: 5) {
                    Text("Storage Health")
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                    Text(storageHealthStatus)
                        .font(.system(.title3, weight: .black).width(.compressed))
                        .foregroundStyle(AppPalette.acid)
                    Text(storageHealthDetail)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineSpacing(2)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(18)
        .memoryCard(cornerRadius: 30)
    }

    private var refreshInsightCard: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "clock.arrow.2.circlepath")
                .font(.title3.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(width: 46, height: 46)
                .background(AppPalette.elevatedBase.opacity(0.72), in: .rect(cornerRadius: 16, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(AppPalette.brightStroke.opacity(0.60), lineWidth: 1)
                }

            VStack(alignment: .leading, spacing: 5) {
                Text("New Since Last Scan")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Text(refreshInsightText)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineSpacing(2)
            }
        }
        .padding(18)
        .memoryCard(cornerRadius: 30)
    }

    private var quickActionsRow: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 148), spacing: 12)], spacing: 12) {
            quickActionButton(title: "Scan Again", icon: "arrow.clockwise.circle.fill") {
                Task { await viewModel.startSmartScan() }
            }
            .disabled(viewModel.isScanning)

            quickActionButton(title: "Go to Review", icon: "checklist.checked") {
                withAnimation(.snappy) {
                    viewModel.selectTab(.review)
                }
            }

            quickActionButton(title: "Permissions", icon: "person.crop.circle.badge.questionmark") {
                handlePermissionsQuickAction()
            }

            quickActionButton(title: "View Privacy", icon: "lock.shield.fill") {
                withAnimation(.snappy) {
                    viewModel.selectTab(.protect)
                }
            }
        }
    }

    private var scanProgressCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("Scanning your photo library…")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.primaryText.opacity(0.86))
                Spacer()
                Text(viewModel.scanProgress.formatted(.percent.precision(.fractionLength(0))))
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.acid)
            }
            AnimatedScanLineView(height: 8)
            Text(viewModel.scanProgressDetail)
                .font(.caption2.weight(.black))
                .foregroundStyle(AppPalette.mutedText)
                .contentTransition(.numericText())
        }
        .padding(13)
        .premiumGlassControl(cornerRadius: 20)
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
            return viewModel.scanProgress.formatted(.percent.precision(.fractionLength(0)))
        }
        if viewModel.phase == .cleaned {
            return viewModel.cleanedMB.storageFormatted
        }
        return viewModel.totalReclaimableMB.storageFormatted
    }

    private var heroCaption: String {
        if viewModel.isScanning { return "Scanning your memories" }
        if viewModel.phase == .cleaned { return "Cleaned safely" }
        return "Potential space to reclaim"
    }

    private var horizontalPadding: CGFloat {
        UIDevice.current.userInterfaceIdiom == .pad ? 28 : 20
    }

    private var buttonTitle: String {
        if viewModel.isScanning { return "Scanning..." }
        if viewModel.phase == .ready { return "Scan Again" }
        if viewModel.phase == .cleaned { return "Rescan Library" }
        return "Start Smart Scan"
    }

    private var recommendedCluster: CleanerCluster? {
        viewModel.clusters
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
        guard let recommendedCluster else {
            return "Your scan results are ready. Open Review anytime to inspect every recommendation."
        }

        switch recommendedCluster.kind {
        case .duplicates:
            return "Review Exact Duplicates first — this is the safest cleanup opportunity."
        case .similar:
            return "Review Similar Photos first — this has your highest potential savings."
        case .screenshots:
            return "Review Screenshot Pileup first — old captures and confirmations are ready to inspect."
        case .blurry:
            return "Review Blurry Photos first — low-quality shots are queued for manual approval."
        case .videos:
            return "Review Large Videos first — this is the biggest storage win available now."
        case .contacts:
            return "Review Duplicate Contacts — no storage impact, but it can organize your phone quickly."
        }
    }

    private var smartNextStepButtonTitle: String {
        recommendedCluster == nil || viewModel.isScanning ? "Go to Review" : "Review Recommended"
    }

    private var scanStatusSummary: String {
        if viewModel.isScanning { return "Preparing recommendations while you stay in control." }
        if viewModel.isUsingCachedResults { return "Cached results are available and can be refreshed anytime." }
        return "Recommendations are ready for safe review."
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

    private var storageHealthStatus: String {
        switch viewModel.totalReclaimableMB {
        case 0..<500:
            return "Excellent"
        case 500..<2500:
            return "Good"
        case 2500..<10000:
            return "Needs Attention"
        default:
            return "Heavy Cleanup Recommended"
        }
    }

    private var storageHealthIcon: String {
        switch viewModel.totalReclaimableMB {
        case 0..<500:
            return "checkmark.seal.fill"
        case 500..<2500:
            return "gauge.with.dots.needle.33percent"
        case 2500..<10000:
            return "gauge.with.dots.needle.67percent"
        default:
            return "externaldrive.fill.badge.exclamationmark"
        }
    }

    private var storageHealthDetail: String {
        if viewModel.totalReclaimableMB <= 0 {
            return "No major cleanup opportunities are currently waiting for review."
        }
        return "\(viewModel.totalReclaimableMB.storageFormatted) is available for review across \(viewModel.totalIssueCount.compactCountFormatted) detected items."
    }

    private var refreshInsightText: String {
        if viewModel.isScanning {
            return "Scanning now. New recommendations will appear in Review as soon as the refresh completes."
        }
        if viewModel.lastScanDate == nil {
            return "Run your first scan to create a fresh cleanup plan for photos, videos, and contacts."
        }
        return "Your scan results are ready. Scan again anytime to refresh your cleanup plan with newly added photos and videos."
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

    private func quickActionButton(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                    .frame(width: 34, height: 34)
                    .background(AppPalette.elevatedBase.opacity(0.74), in: .circle)
                    .overlay { Circle().stroke(AppPalette.brightStroke.opacity(0.55), lineWidth: 1) }
                Text(title)
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 86)
            .padding(.vertical, 10)
            .memoryCard(cornerRadius: 24)
        }
        .buttonStyle(PremiumPressButtonStyle())
    }

    private func recommendationScore(for cluster: CleanerCluster) -> Double {
        let safetyBoost: Double
        switch cluster.kind {
        case .duplicates:
            safetyBoost = 1_400
        case .videos:
            safetyBoost = 1_200
        case .similar:
            safetyBoost = 1_000
        case .screenshots:
            safetyBoost = 760
        case .blurry:
            safetyBoost = 680
        case .contacts:
            safetyBoost = cluster.itemCount > 0 ? 520 : 0
        }

        return safetyBoost + (Double(cluster.reclaimableMB) * 0.35) + (Double(cluster.itemCount) * 0.8) + (cluster.confidence * 220)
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

    private func handlePermissionsQuickAction() {
        if viewModel.access == .notDetermined || viewModel.contactAccess == .notDetermined {
            Task { await viewModel.startSmartScan() }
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
            Task { await viewModel.startSmartScan() }
            return
        }
        openSettings()
    }

    private func handleContactPermissionAction() {
        if viewModel.contactAccess == .notDetermined {
            Task { await viewModel.startSmartScan() }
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
