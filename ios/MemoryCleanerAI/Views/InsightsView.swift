import SwiftUI

struct InsightsView: View {
    let viewModel: CleanerViewModel
    @State private var deviceStorage: DeviceStorageSnapshot = .unavailable
    @State private var isRefreshingStorageInsights: Bool = true
    @State private var didRequestStorageRefresh: Bool = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                insightsHeader
                storageOverviewHeroCard
                mediaBreakdownSection
                cleanupOpportunityCard
                storageCoachCard
                supportingInsightCards
            }
            .padding(.horizontal, horizontalPadding)
            .padding(.top, 12)
            .padding(.bottom, 120)
        }
        .scrollIndicators(.hidden)
        .animation(.snappy(duration: 0.28), value: viewModel.phase)
        .animation(.snappy(duration: 0.22), value: isRefreshingStorageInsights)
        .task {
            await refreshDeviceStorageIfNeeded()
        }
    }

    private var insightsHeader: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Insights")
                .font(.system(size: 44, weight: .black, design: .rounded).width(.compressed))
                .foregroundStyle(AppPalette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.82)

            Text("Understand your storage. Optimize smarter.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var storageOverviewHeroCard: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: "internaldrive.fill")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                    .frame(width: 34, height: 34)
                    .background(AppPalette.acid.opacity(0.12), in: .rect(cornerRadius: 12, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(AppPalette.acid.opacity(0.28), lineWidth: 1)
                    }

                VStack(alignment: .leading, spacing: 3) {
                    Text("Storage Overview")
                        .font(.caption.weight(.black))
                        .kerning(1.7)
                        .textCase(.uppercase)
                        .foregroundStyle(AppPalette.acid)
                    Text(storageOverviewSubtitle)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineLimit(2)
                }

                Spacer(minLength: 0)
            }

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 22) {
                    storageDetailColumn
                        .frame(maxWidth: .infinity, alignment: .leading)

                    storageRingPanel
                        .frame(width: 178, height: 178)
                        .padding(.trailing, 4)
                }

                VStack(alignment: .center, spacing: 22) {
                    storageRingPanel
                        .frame(maxWidth: .infinity)
                        .frame(height: 214)

                    storageDetailColumn
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(22)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(AppPalette.acid.opacity(0.20))
                .frame(width: 250, height: 250)
                .blur(radius: 58)
                .offset(x: 92, y: -96)
        }
        .background(alignment: .bottomLeading) {
            Circle()
                .fill(AppPalette.yellowGlow.opacity(0.12))
                .frame(width: 180, height: 180)
                .blur(radius: 44)
                .offset(x: -82, y: 66)
        }
        .memoryCard(cornerRadius: 32)
        .overlay {
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .stroke(AppPalette.acid.opacity(0.40), lineWidth: 1.05)
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Storage Overview. Device \(deviceStorage.deviceName). Total storage \(deviceStorage.totalText). Used storage \(deviceStorage.usedText). Available storage \(deviceStorage.availableText). Storage used \(deviceStorage.usedPercentText). Health \(deviceStorage.storageHealthTitle).")
    }

    private var storageRingPanel: some View {
        ZStack {
            Circle()
                .fill(AppPalette.acid.opacity(0.10))
                .frame(width: 198, height: 198)
                .blur(radius: 28)

            ForEach(0..<12, id: \.self) { index in
                Circle()
                    .fill(AppPalette.acid.opacity(index.isMultiple(of: 3) ? 0.44 : 0.20))
                    .frame(width: index.isMultiple(of: 4) ? 4 : 2.5, height: index.isMultiple(of: 4) ? 4 : 2.5)
                    .offset(
                        x: cos(Double(index) * 0.72) * CGFloat(82 + (index % 3) * 5),
                        y: sin(Double(index) * 0.72) * CGFloat(82 + (index % 4) * 4)
                    )
                    .allowsHitTesting(false)
            }

            if isRefreshingStorageInsights && deviceStorage.usedFraction == nil {
                StorageRingSkeletonView(size: 172, lineWidth: 18)
            } else {
                StorageDashboardRingView(
                    progress: deviceStorage.usedFraction,
                    centerTitle: ringPercentText,
                    centerSubtitle: "Used",
                    size: 172,
                    lineWidth: 18
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var storageDetailColumn: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 7) {
                Text("Device")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppPalette.mutedText)
                Text(deviceStorage.deviceName)
                    .font(.system(.title3, weight: .black).width(.compressed))
                    .foregroundStyle(AppPalette.primaryText)
                    .lineLimit(2)
                    .minimumScaleFactor(0.68)
            }

            LazyVGrid(columns: storageDetailGridColumns, alignment: .leading, spacing: 10) {
                storageDetailChip(title: "Total Storage", value: deviceStorage.totalText)
                storageDetailChip(title: "Used", value: deviceStorage.usedText, isHighlighted: true)
                storageDetailChip(title: "Available", value: deviceStorage.availableText)
                storageDetailChip(title: "Storage Used", value: deviceStorage.usedPercentText, isHighlighted: true)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Storage Health")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.mutedText)
                storageHealthBadge
            }
        }
    }

    private var storageDetailGridColumns: [GridItem] {
        [
            GridItem(.flexible(minimum: 118), spacing: 10),
            GridItem(.flexible(minimum: 118), spacing: 10)
        ]
    }

    private func storageDetailChip(title: String, value: String, isHighlighted: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.caption2.weight(.black))
                .textCase(.uppercase)
                .foregroundStyle(AppPalette.mutedText)
                .lineLimit(1)
                .minimumScaleFactor(0.72)

            Text(value)
                .font(.system(.subheadline, weight: .black).width(.condensed))
                .foregroundStyle(isHighlighted && value != "Not available" ? AppPalette.acid : AppPalette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.62)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(AppPalette.void.opacity(0.34), in: .rect(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(isHighlighted ? AppPalette.acid.opacity(0.26) : AppPalette.border.opacity(0.46), lineWidth: 1)
        }
    }

    private var storageHealthBadge: some View {
        HStack(spacing: 8) {
            Image(systemName: storageHealthIconName)
                .font(.caption.weight(.black))
            Text(deviceStorage.storageHealthTitle)
                .font(.caption.weight(.black))
                .lineLimit(1)
                .minimumScaleFactor(0.76)
        }
        .foregroundStyle(AppPalette.acid)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(AppPalette.void.opacity(0.52), in: .capsule)
        .overlay {
            Capsule()
                .stroke(AppPalette.acid.opacity(0.34), lineWidth: 1)
        }
        .shadow(color: AppPalette.acid.opacity(0.14), radius: 12, y: 6)
    }

    private var mediaBreakdownSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Media Breakdown")
                    .font(.system(.title3, weight: .black).width(.compressed))
                    .foregroundStyle(AppPalette.primaryText)
                Text("Photos, videos, and screenshots Memory Cleaner AI can review.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if viewModel.isScanning {
                SectionLoadingCardView(title: "Refreshing media breakdown", rowCount: 3, showsHeader: false, showsMetricPills: false)
            } else {
                VStack(spacing: 10) {
                    ForEach(mediaBreakdownItems) { item in
                        mediaMetricCard(item)
                    }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.985, anchor: .top)))
            }
        }
        .padding(18)
        .memoryCard(cornerRadius: 28)
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(AppPalette.border.opacity(0.70), lineWidth: 1)
                .allowsHitTesting(false)
        }
    }

    private func mediaMetricCard(_ item: InsightMediaMetric) -> some View {
        HStack(alignment: .center, spacing: 13) {
            Image(systemName: item.iconName)
                .font(.title3.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(width: 42, height: 42)
                .background(AppPalette.acid.opacity(0.10), in: .rect(cornerRadius: 15, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .stroke(AppPalette.acid.opacity(0.22), lineWidth: 1)
                }
                .shadow(color: AppPalette.acid.opacity(0.20), radius: 10, y: 4)

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                Text(item.countText)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
                Text(item.storageText)
                    .font(.system(.headline, weight: .black).width(.condensed))
                    .foregroundStyle(item.storageText == "Not available" ? AppPalette.mutedText : AppPalette.acid)
                    .lineLimit(1)
                    .minimumScaleFactor(0.58)
                Text("Storage")
                    .font(.caption2.weight(.black))
                    .textCase(.uppercase)
                    .foregroundStyle(AppPalette.mutedText)
                    .lineLimit(1)
            }
            .frame(minWidth: 86, alignment: .trailing)
        }
        .padding(14)
        .background(AppPalette.void.opacity(0.24), in: .rect(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppPalette.border.opacity(0.46), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
    }

    private var cleanupOpportunityCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 14) {
                ZStack {
                    Circle()
                        .fill(AppPalette.acid.opacity(0.12))
                        .frame(width: 58, height: 58)
                        .blur(radius: 10)
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 28, weight: .black))
                        .foregroundStyle(AppPalette.acid)
                        .shadow(color: AppPalette.acid.opacity(0.48), radius: 12)
                }
                .frame(width: 58, height: 58)

                VStack(alignment: .leading, spacing: 5) {
                    Text("Cleanup Opportunity")
                        .font(.caption.weight(.black))
                        .kerning(1.7)
                        .textCase(.uppercase)
                        .foregroundStyle(AppPalette.acid)
                    Text("We found photos, videos, and screenshots you can review safely.")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .bottom, spacing: 14) {
                    reclaimableSpaceBlock
                    Spacer(minLength: 12)
                    reviewAndCleanButton
                }

                VStack(alignment: .leading, spacing: 14) {
                    reclaimableSpaceBlock
                    reviewAndCleanButton
                }
            }
        }
        .padding(18)
        .background(alignment: .leading) {
            Circle()
                .fill(AppPalette.acid.opacity(0.18))
                .frame(width: 140, height: 140)
                .blur(radius: 34)
                .offset(x: -54, y: 30)
        }
        .memoryCard(cornerRadius: 28)
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(AppPalette.acid.opacity(0.42), lineWidth: 1.05)
                .allowsHitTesting(false)
        }
    }

    private var reclaimableSpaceBlock: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(cleanupOpportunityValue)
                .font(.system(size: 40, weight: .black, design: .rounded).width(.compressed))
                .foregroundStyle(AppPalette.acid)
                .lineLimit(1)
                .minimumScaleFactor(0.54)
                .contentTransition(.numericText())
            Text("Reclaimable from media")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppPalette.mutedText)
                .lineLimit(1)
                .minimumScaleFactor(0.76)
        }
    }

    private var reviewAndCleanButton: some View {
        Button {
            withAnimation(.snappy(duration: 0.22)) {
                viewModel.selectTab(.review)
            }
        } label: {
            HStack(spacing: 8) {
                Text("Review & Clean")
                Image(systemName: "chevron.right")
            }
            .font(.subheadline.weight(.black))
            .foregroundStyle(AppPalette.ink)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 46)
            .padding(.horizontal, 18)
            .background(AppPalette.actionGradient, in: .capsule)
            .shadow(color: AppPalette.acid.opacity(0.30), radius: 16, y: 8)
        }
        .buttonStyle(PremiumPressButtonStyle())
        .accessibilityLabel("Review and clean")
    }

    private var storageCoachCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 13) {
                Image(systemName: storageCoachIconName)
                    .font(.title3.weight(.black))
                    .foregroundStyle(AppPalette.ink)
                    .frame(width: 46, height: 46)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 16, style: .continuous))
                    .shadow(color: AppPalette.acid.opacity(0.22), radius: 14, y: 8)

                VStack(alignment: .leading, spacing: 5) {
                    Text("Storage Coach")
                        .font(.system(.title3, weight: .black).width(.compressed))
                        .foregroundStyle(AppPalette.primaryText)
                    Text(storageCoachMessage)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 10)], spacing: 10) {
                coachMetricPill(title: "Queue", value: viewModel.reviewClusters.count.compactCountFormatted)
                coachMetricPill(title: "Waiting", value: viewModel.totalIssueCount.compactCountFormatted)
                coachMetricPill(title: "Can Free", value: viewModel.totalReclaimableMB.storageFormatted)
            }

            Button {
                withAnimation(.snappy(duration: 0.22)) {
                    viewModel.selectTab(viewModel.hasCompletedScanResults ? .review : .clean)
                }
            } label: {
                Label(viewModel.hasCompletedScanResults ? "Open Review Queue" : "Start First Scan", systemImage: viewModel.hasCompletedScanResults ? "square.stack.3d.up.fill" : "sparkles")
                    .font(.caption.weight(.black))
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .foregroundStyle(AppPalette.acid)
                    .premiumGlassControl(cornerRadius: 22)
            }
            .buttonStyle(PremiumPressButtonStyle())
        }
        .padding(18)
        .memoryCard(cornerRadius: 28)
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(AppPalette.acid.opacity(0.26), lineWidth: 1)
                .allowsHitTesting(false)
        }
    }

    private var supportingInsightCards: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            supportCard(title: "Last Scan", value: lastScanText, iconName: "clock.fill")
            supportCard(title: "Safe Review Only", value: "Nothing is deleted automatically.", iconName: "checkmark.shield.fill")
        }
    }

    private func coachMetricPill(title: String, value: String) -> some View {
        VStack(spacing: 5) {
            Text(value)
                .font(.system(.headline, weight: .black).width(.condensed))
                .foregroundStyle(AppPalette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.68)
            Text(title)
                .font(.caption2.weight(.black))
                .foregroundStyle(AppPalette.mutedText)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 11)
        .padding(.horizontal, 8)
        .background(AppPalette.void.opacity(0.32), in: .rect(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(AppPalette.border.opacity(0.44), lineWidth: 1)
        }
    }

    private func supportCard(title: String, value: String, iconName: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: iconName)
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(width: 34, height: 34)
                .background(AppPalette.acid.opacity(0.11), in: .rect(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(AppPalette.acid.opacity(0.18), lineWidth: 1)
                }

            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineLimit(1)
                Text(value)
                    .font(.subheadline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText.opacity(0.94))
                    .lineLimit(3)
                    .minimumScaleFactor(0.72)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 126, alignment: .topLeading)
        .padding(15)
        .memoryCard(cornerRadius: 24)
    }

    private var mediaBreakdownItems: [InsightMediaMetric] {
        [
            InsightMediaMetric(
                id: "photos",
                title: "Photos",
                countText: photoCountText,
                storageText: photoStorageText,
                iconName: "photo.on.rectangle.angled"
            ),
            InsightMediaMetric(
                id: "videos",
                title: "Videos",
                countText: videoCountText,
                storageText: videoStorageText,
                iconName: "video.fill"
            ),
            InsightMediaMetric(
                id: "screenshots",
                title: "Screenshots",
                countText: screenshotCountText,
                storageText: screenshotStorageText,
                iconName: "iphone.gen3"
            )
        ]
    }

    private var photoCountText: String {
        guard viewModel.access.canRead else { return "Not available" }
        return itemCountText(viewModel.snapshot.imageCount)
    }

    private var screenshotCountText: String {
        guard viewModel.access.canRead else { return "Not available" }
        return itemCountText(viewModel.snapshot.screenshotCount)
    }

    private var videoCountText: String {
        guard viewModel.access.canRead else { return "Not available" }
        guard let count = videoItemCount else { return "Not available" }
        return itemCountText(count)
    }

    private var photoStorageText: String {
        guard viewModel.access.canRead else { return "Not available" }
        return storageText(forMegabytes: viewModel.snapshot.estimatedStorageInMB)
    }

    private var screenshotStorageText: String {
        guard viewModel.access.canRead else { return "Not available" }
        let screenshotCluster = viewModel.reviewClusters.first { $0.kind == .screenshots }
        guard let reclaimableMB = screenshotCluster?.reclaimableMB else { return "Not available" }
        return storageText(forMegabytes: reclaimableMB)
    }

    private var videoStorageText: String {
        guard viewModel.access.canRead else { return "Not available" }
        guard let videoCluster else { return "Not available" }
        return storageText(forMegabytes: videoCluster.videoSummary.originalStorageMB)
    }

    private var videoItemCount: Int? {
        guard let videoCluster else { return nil }
        let scanned = videoCluster.videoSummary.videosScanned
        return scanned > 0 ? scanned : videoCluster.itemCount
    }

    private var videoCluster: CleanerCluster? {
        viewModel.clusters.first { $0.kind == .videos } ?? viewModel.reviewClusters.first { $0.kind == .videos }
    }

    private var mediaCleanupClusters: [CleanerCluster] {
        viewModel.reviewClusters.filter { cluster in
            !viewModel.reviewedClusterIDs.contains(cluster.id) && mediaCleanupKinds.contains(cluster.kind)
        }
    }

    private var mediaCleanupKinds: Set<ClusterKind> {
        [
            .duplicates,
            .similar,
            .selfies,
            .livePhotos,
            .screenRecordings,
            .bursts,
            .screenshots,
            .animated,
            .rawPhotos,
            .blurry,
            .videos,
            .proResVideos,
            .allVideos,
            .compressedVideos
        ]
    }

    private var storageCoachMessage: String {
        if viewModel.isScanning {
            return "Scan is running. I’ll update the best storage move as soon as the queue refreshes."
        }
        guard viewModel.hasCompletedScanResults else {
            return "Run one manual scan to unlock storage guidance, category counts, and safe review recommendations."
        }
        if viewModel.totalReclaimableMB <= 0 {
            return "Your library looks organized. Scan again later after new photos or videos are added."
        }
        return "Start with the Review Queue. Focus on the largest categories first, then finish with screenshots and smaller photo groups."
    }

    private var storageCoachIconName: String {
        if viewModel.isScanning { return "waveform.path.ecg" }
        if !viewModel.hasCompletedScanResults { return "sparkles" }
        return viewModel.totalReclaimableMB > 0 ? "target" : "checkmark.seal.fill"
    }

    private var cleanupOpportunityValue: String {
        let reclaimableMB = mediaCleanupClusters.reduce(0) { $0 + $1.reclaimableMB }
        return reclaimableMB.storageFormatted
    }

    private var lastScanText: String {
        guard let lastScanDate = viewModel.lastScanDate else { return "Not scanned yet" }
        return lastScanDate.formatted(date: .abbreviated, time: .shortened)
    }

    private var storageOverviewSubtitle: String {
        isRefreshingStorageInsights ? "Refreshing storage insights…" : "Current storage status for your device"
    }

    private var ringPercentText: String {
        guard deviceStorage.usedFraction != nil else { return "N/A" }
        return deviceStorage.usedPercentText
    }

    private func refreshDeviceStorageIfNeeded() async {
        guard !didRequestStorageRefresh else { return }
        didRequestStorageRefresh = true
        isRefreshingStorageInsights = true
        try? await Task.sleep(for: .milliseconds(90))
        let snapshot = DeviceStorageSnapshot.current()
        withAnimation(.smooth(duration: 0.24)) {
            deviceStorage = snapshot
            isRefreshingStorageInsights = false
        }
    }

    private var storageHealthIconName: String {
        switch deviceStorage.storageHealthTitle {
        case "Excellent":
            return "checkmark.seal.fill"
        case "Good":
            return "checkmark.circle.fill"
        case "Needs Attention":
            return "exclamationmark.circle.fill"
        case "Almost Full":
            return "exclamationmark.triangle.fill"
        default:
            return "questionmark.circle.fill"
        }
    }

    private func itemCountText(_ count: Int) -> String {
        count == 1 ? "1 item" : "\(count.compactCountFormatted) items"
    }

    private func storageText(forMegabytes megabytes: Int) -> String {
        megabytes.storageFormatted
    }

    private var horizontalPadding: CGFloat {
        UIDevice.current.userInterfaceIdiom == .pad ? 28 : 20
    }
}

private struct StorageRingSkeletonView: View {
    let size: CGFloat
    let lineWidth: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(AppPalette.acid.opacity(0.10))
                .frame(width: size, height: size)
                .blur(radius: 14)

            Circle()
                .stroke(AppPalette.divider.opacity(0.55), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))

            Circle()
                .trim(from: 0.08, to: 0.62)
                .stroke(AppPalette.acid.opacity(0.42), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: AppPalette.acid.opacity(0.26), radius: 14)

            VStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(AppPalette.mutedIcon.opacity(0.34))
                    .frame(width: 70, height: 26)
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(AppPalette.acid.opacity(0.18))
                    .frame(width: 46, height: 10)
            }
        }
        .frame(width: size, height: size)
        .loadingShimmer()
        .accessibilityLabel("Refreshing storage insights")
    }
}

private struct StorageDashboardRingView: View {
    let progress: Double?
    let centerTitle: String
    let centerSubtitle: String
    let size: CGFloat
    let lineWidth: CGFloat

    private var clampedProgress: Double {
        guard let progress else { return 0 }
        return min(1, max(0, progress))
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [AppPalette.acid.opacity(0.16), AppPalette.void.opacity(0.70), .clear],
                        center: .center,
                        startRadius: 8,
                        endRadius: size * 0.58
                    )
                )

            Circle()
                .stroke(AppPalette.divider.opacity(0.55), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))

            Circle()
                .trim(from: 0, to: clampedProgress)
                .stroke(
                    AngularGradient(
                        colors: [AppPalette.acid, Color(red: 1.000, green: 0.922, blue: 0.384), AppPalette.yellowGlow, AppPalette.acid],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: AppPalette.acid.opacity(0.62), radius: 18)
                .shadow(color: AppPalette.yellowGlow.opacity(0.28), radius: 7)
                .animation(.spring(response: 0.56, dampingFraction: 0.86), value: clampedProgress)

            Circle()
                .stroke(AppPalette.acid.opacity(0.10), style: StrokeStyle(lineWidth: 1, dash: [4, 9]))
                .padding(lineWidth * 1.45)

            VStack(spacing: 2) {
                Text(centerTitle)
                    .font(.system(size: centerTitle == "N/A" ? 34 : 42, weight: .black, design: .rounded).width(.compressed))
                    .foregroundStyle(AppPalette.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
                    .contentTransition(.numericText())
                Text(centerSubtitle)
                    .font(.caption.weight(.black))
                    .kerning(1.2)
                    .textCase(.uppercase)
                    .foregroundStyle(AppPalette.mutedText)
            }
            .padding(.horizontal, 14)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Storage used")
        .accessibilityValue(centerTitle == "N/A" ? "Not available" : centerTitle)
    }
}

private struct InsightMediaMetric: Identifiable, Hashable {
    let id: String
    let title: String
    let countText: String
    let storageText: String
    let iconName: String
}
