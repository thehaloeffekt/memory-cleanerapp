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
                prioritySection
                privacyNote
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

    private var prioritySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("AI Cleanup Plan")
                        .font(.system(.title3, weight: .black).width(.compressed))
                        .foregroundStyle(AppPalette.primaryText)
                    Text("Biggest wins first, nothing deleted automatically")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppPalette.mutedText)
                }
                Spacer()
                Button {
                    withAnimation(.snappy) {
                        viewModel.selectTab(.review)
                    }
                } label: {
                    Text("See all")
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppPalette.acid)
                        .frame(minHeight: 44)
                        .padding(.horizontal, 14)
                        .background(AppPalette.elevatedBase.opacity(0.70), in: .capsule)
                        .overlay {
                            Capsule().stroke(AppPalette.brightStroke.opacity(0.75), lineWidth: 1)
                        }
                }
                .buttonStyle(PremiumPressButtonStyle())
            }

            if viewModel.isScanning {
                SectionLoadingCardView(title: "Building AI cleanup plan", rowCount: 3, showsHeader: false, showsMetricPills: false)
            } else {
                ForEach(Array(viewModel.clusters.prefix(3).enumerated()), id: \.element.id) { index, cluster in
                    CleanerClusterCardView(cluster: cluster, isReviewed: viewModel.reviewedClusterIDs.contains(cluster.id)) {
                        viewModel.openReview(cluster)
                    }
                    .equatable()
                    .contentReveal(delay: min(0.08, Double(index) * 0.025))
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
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
