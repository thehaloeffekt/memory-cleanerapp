import SwiftUI

struct InsightsView: View {
    let viewModel: CleanerViewModel
    @State private var deviceStorage: DeviceStorageSnapshot = .unavailable

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                insightsHeader
                deviceOverviewHeroCard
                mediaBreakdownGrid
                cleanupOpportunityCard
                nonRedundantInsightCards
            }
            .padding(.horizontal, horizontalPadding)
            .padding(.top, 10)
            .padding(.bottom, 112)
        }
        .scrollIndicators(.hidden)
        .animation(.snappy(duration: 0.28), value: viewModel.phase)
        .task {
            deviceStorage = DeviceStorageSnapshot.current()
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
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var deviceOverviewHeroCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    Image(systemName: "iphone.gen3")
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.acid)
                        .frame(width: 30, height: 30)
                        .background(AppPalette.acid.opacity(0.10), in: .rect(cornerRadius: 10, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(AppPalette.acid.opacity(0.38), lineWidth: 1)
                        }

                    Text("Device Overview")
                        .font(.caption.weight(.black))
                        .kerning(1.8)
                        .textCase(.uppercase)
                        .foregroundStyle(AppPalette.acid)

                    Spacer(minLength: 0)
                }

                Text("Current storage status for your device")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
            }

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 16) {
                    deviceStatColumn
                        .frame(maxWidth: .infinity, alignment: .leading)
                    deviceGraphicPanel
                        .frame(width: 190, height: 226)
                }

                VStack(alignment: .leading, spacing: 18) {
                    deviceGraphicPanel
                        .frame(maxWidth: .infinity)
                        .frame(height: 228)
                    deviceStatColumn
                }
            }
        }
        .padding(22)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(AppPalette.acid.opacity(0.20))
                .frame(width: 250, height: 250)
                .blur(radius: 58)
                .offset(x: 96, y: -92)
        }
        .background(alignment: .bottom) {
            Ellipse()
                .fill(AppPalette.yellowGlow.opacity(0.18))
                .frame(width: 230, height: 72)
                .blur(radius: 24)
                .offset(x: 78, y: 36)
        }
        .memoryCard(cornerRadius: 32)
        .overlay {
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .stroke(AppPalette.acid.opacity(0.40), lineWidth: 1.05)
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Device Overview. Device \(deviceStorage.deviceName). Total storage \(deviceStorage.totalText). Used storage \(deviceStorage.usedText). Available storage \(deviceStorage.availableText). Storage used \(deviceStorage.usedPercentText). Health \(deviceStorage.storageHealthTitle).")
    }

    private var deviceStatColumn: some View {
        VStack(alignment: .leading, spacing: 16) {
            labeledValue(label: "Device", value: deviceStorage.deviceName, valueFont: .system(.title3, weight: .black).width(.compressed))

            Divider()
                .background(AppPalette.divider.opacity(0.55))

            labeledValue(label: "Total Storage", value: deviceStorage.totalText, valueFont: .system(.title2, weight: .black).width(.compressed))

            VStack(alignment: .leading, spacing: 8) {
                legendRow(color: AppPalette.acid, title: "Used", value: deviceStorage.usedText)
                legendRow(color: AppPalette.mutedIcon.opacity(0.70), title: "Available", value: deviceStorage.availableText)
            }

            heroStorageBar

            Divider()
                .background(AppPalette.divider.opacity(0.55))

            labeledValue(label: "Storage Used", value: deviceStorage.usedPercentText, valueFont: .system(size: 34, weight: .black, design: .rounded).width(.compressed), valueColor: AppPalette.acid)

            VStack(alignment: .leading, spacing: 8) {
                Text("Storage Health")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppPalette.mutedText)
                storageHealthBadge
            }
        }
    }

    private func labeledValue(label: String, value: String, valueFont: Font, valueColor: Color = AppPalette.primaryText) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppPalette.mutedText)
            Text(value)
                .font(valueFont)
                .foregroundStyle(valueColor)
                .lineLimit(2)
                .minimumScaleFactor(0.68)
                .contentTransition(.numericText())
        }
    }

    private var heroStorageBar: some View {
        VStack(alignment: .leading, spacing: 7) {
            GeometryReader { proxy in
                let progress = CGFloat(deviceStorage.usedFraction ?? 0)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(AppPalette.divider.opacity(0.46))
                    Capsule()
                        .fill(AppPalette.actionGradient)
                        .frame(width: max(8, proxy.size.width * progress))
                        .shadow(color: AppPalette.acid.opacity(0.36), radius: 10)
                }
            }
            .frame(height: 8)

            HStack(spacing: 8) {
                Text(deviceStorage.storageSummaryText)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                Spacer(minLength: 6)
                Text("\(deviceStorage.freePercentText) free")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.primaryText.opacity(0.90))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Storage bar. \(deviceStorage.storageSummaryText). \(deviceStorage.freePercentText) free.")
    }

    private var deviceGraphicPanel: some View {
        ZStack {
            ForEach(0..<18, id: \.self) { index in
                let angle = Double(index) * 0.58
                let radius = CGFloat(68 + (index % 5) * 8)
                Circle()
                    .fill(AppPalette.acid.opacity(index.isMultiple(of: 3) ? 0.48 : 0.22))
                    .frame(width: CGFloat(2 + (index % 3)), height: CGFloat(2 + (index % 3)))
                    .blur(radius: index.isMultiple(of: 4) ? 0.6 : 0)
                    .offset(x: cos(angle) * radius + 18, y: sin(angle) * radius - 10)
            }

            StorageRingView(progress: deviceStorage.usedFraction ?? 0, lineWidth: 18, size: 190, tint: AppPalette.acid)
                .shadow(color: AppPalette.acid.opacity(0.30), radius: 28)

            deviceIllustration
                .frame(width: 94, height: 166)
                .offset(x: 12)

            VStack(spacing: 2) {
                Text(deviceStorage.usedPercentText)
                    .font(.system(.title3, weight: .black).width(.compressed))
                    .foregroundStyle(AppPalette.primaryText)
                Text("Used")
                    .font(.caption2.weight(.black))
                    .foregroundStyle(AppPalette.mutedText)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(AppPalette.void.opacity(0.72), in: .capsule)
            .overlay {
                Capsule()
                    .stroke(AppPalette.acid.opacity(0.22), lineWidth: 1)
            }
            .offset(x: -58, y: 76)
        }
    }

    private var deviceIllustration: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [AppPalette.primaryText.opacity(0.18), AppPalette.elevatedBase.opacity(0.98), AppPalette.void.opacity(0.94)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [AppPalette.primaryText.opacity(0.34), AppPalette.border.opacity(0.92), AppPalette.acid.opacity(0.30)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.25
                        )
                }
                .shadow(color: .black.opacity(0.62), radius: 18, y: 15)
                .shadow(color: AppPalette.acid.opacity(0.18), radius: 18, y: 8)

            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(AppPalette.void.opacity(0.92))
                .padding(7)
                .overlay {
                    LinearGradient(
                        colors: [.clear, AppPalette.primaryText.opacity(0.18), .clear],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .clipShape(.rect(cornerRadius: 22, style: .continuous))
                    .padding(7)
                }
                .overlay(alignment: .top) {
                    Capsule()
                        .fill(AppPalette.void)
                        .frame(width: 34, height: 8)
                        .overlay {
                            Capsule()
                                .stroke(AppPalette.primaryText.opacity(0.18), lineWidth: 0.8)
                        }
                        .padding(.top, 12)
                }
                .overlay(alignment: .center) {
                    VStack(spacing: 8) {
                        Image(systemName: "sparkles")
                            .font(.title2.weight(.black))
                            .foregroundStyle(AppPalette.acid)
                            .shadow(color: AppPalette.acid.opacity(0.62), radius: 12)
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(AppPalette.acid.opacity(0.20))
                            .frame(width: 42, height: 6)
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(AppPalette.primaryText.opacity(0.11))
                            .frame(width: 54, height: 5)
                    }
                    .padding(.top, 16)
                }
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
        .background(AppPalette.acid.opacity(0.12), in: .capsule)
        .overlay {
            Capsule()
                .stroke(AppPalette.acid.opacity(0.30), lineWidth: 1)
        }
        .shadow(color: AppPalette.acid.opacity(0.14), radius: 12, y: 6)
    }

    private var storageHealthIconName: String {
        switch deviceStorage.storageHealthTitle {
        case "Good":
            return "checkmark.circle.fill"
        case "Moderate":
            return "gauge.with.dots.needle.50percent"
        case "Needs Attention":
            return "exclamationmark.circle.fill"
        case "Almost Full":
            return "exclamationmark.triangle.fill"
        default:
            return "questionmark.circle.fill"
        }
    }

    private var mediaBreakdownGrid: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Media Breakdown")
                        .font(.system(.title3, weight: .black).width(.compressed))
                        .foregroundStyle(AppPalette.primaryText)
                    Text("A quick view of the categories Memory Cleaner AI can measure.")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                }
                Spacer(minLength: 0)
            }

            LazyVGrid(columns: mediaGridColumns, spacing: 0) {
                ForEach(Array(mediaBreakdownItems.enumerated()), id: \.element.id) { index, item in
                    mediaBreakdownCell(item)
                        .overlay(alignment: .trailing) {
                            if index % 3 != 2 {
                                Rectangle()
                                    .fill(AppPalette.divider.opacity(0.48))
                                    .frame(width: 1)
                                    .padding(.vertical, 10)
                            }
                        }
                        .overlay(alignment: .bottom) {
                            if index < 3 {
                                Rectangle()
                                    .fill(AppPalette.divider.opacity(0.48))
                                    .frame(height: 1)
                                    .padding(.horizontal, 8)
                            }
                        }
                }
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

    private var mediaGridColumns: [GridItem] {
        [
            GridItem(.flexible(minimum: 86), spacing: 0),
            GridItem(.flexible(minimum: 86), spacing: 0),
            GridItem(.flexible(minimum: 86), spacing: 0)
        ]
    }

    private var mediaBreakdownItems: [InsightMediaMetric] {
        [
            InsightMediaMetric(id: "photos", title: "Photos", value: viewModel.snapshot.imageCount.compactCountFormatted, iconName: "photo.on.rectangle.angled"),
            InsightMediaMetric(id: "videos", title: "Videos", value: videoCountText, iconName: "video.fill"),
            InsightMediaMetric(id: "screenshots", title: "Screenshots", value: viewModel.snapshot.screenshotCount.compactCountFormatted, iconName: "iphone.gen3"),
            InsightMediaMetric(id: "audio", title: "Audio Files", value: "Not available", iconName: "waveform"),
            InsightMediaMetric(id: "documents", title: "Documents", value: "Not available", iconName: "doc.text.fill"),
            InsightMediaMetric(id: "other", title: "Other Data", value: "Not available", iconName: "externaldrive.fill")
        ]
    }

    private func mediaBreakdownCell(_ item: InsightMediaMetric) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: item.iconName)
                .font(.title3.weight(.bold))
                .foregroundStyle(AppPalette.acid)
                .frame(width: 34, height: 34)
                .shadow(color: AppPalette.acid.opacity(0.34), radius: 8)

            VStack(alignment: .leading, spacing: 4) {
                Text(item.value)
                    .font(.system(.title3, weight: .black).width(.condensed))
                    .foregroundStyle(item.value == "Not available" ? AppPalette.mutedText : AppPalette.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.56)
                Text(item.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: 96)
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
    }

    private var cleanupOpportunityCard: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 16) {
                cleanupOpportunityIcon
                cleanupOpportunityText
                    .frame(maxWidth: .infinity, alignment: .leading)
                cleanupOpportunityAction
            }

            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 14) {
                    cleanupOpportunityIcon
                    cleanupOpportunityText
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                HStack(alignment: .bottom, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(cleanupOpportunityValue)
                            .font(.system(size: 34, weight: .black, design: .rounded).width(.compressed))
                            .foregroundStyle(AppPalette.acid)
                            .lineLimit(1)
                            .minimumScaleFactor(0.60)
                        Text("Reclaimable Space")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppPalette.mutedText)
                    }
                    Spacer(minLength: 10)
                    reviewAndCleanButton
                }
            }
        }
        .padding(18)
        .background(alignment: .leading) {
            Circle()
                .fill(AppPalette.acid.opacity(0.18))
                .frame(width: 116, height: 116)
                .blur(radius: 28)
                .offset(x: -28)
        }
        .memoryCard(cornerRadius: 28)
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(AppPalette.acid.opacity(0.42), lineWidth: 1.05)
                .allowsHitTesting(false)
        }
    }

    private var cleanupOpportunityIcon: some View {
        ZStack {
            StorageRingView(progress: cleanupOpportunityProgress, lineWidth: 2.5, size: 76, tint: AppPalette.acid)
            Image(systemName: "wand.and.stars")
                .font(.system(size: 30, weight: .black))
                .foregroundStyle(AppPalette.acid)
                .shadow(color: AppPalette.acid.opacity(0.46), radius: 12)
        }
        .frame(width: 86, height: 86)
    }

    private var cleanupOpportunityText: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Cleanup Opportunity")
                .font(.caption.weight(.black))
                .kerning(1.7)
                .textCase(.uppercase)
                .foregroundStyle(AppPalette.acid)
            Text("We found space you can reclaim safely without losing important data.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var cleanupOpportunityAction: some View {
        VStack(alignment: .trailing, spacing: 12) {
            VStack(alignment: .trailing, spacing: 2) {
                Text(cleanupOpportunityValue)
                    .font(.system(size: 34, weight: .black, design: .rounded).width(.compressed))
                    .foregroundStyle(AppPalette.acid)
                    .lineLimit(1)
                    .minimumScaleFactor(0.60)
                Text("Reclaimable Space")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            reviewAndCleanButton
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
            .padding(.horizontal, 16)
            .frame(minHeight: 42)
            .background(AppPalette.actionGradient, in: .capsule)
            .shadow(color: AppPalette.acid.opacity(0.30), radius: 16, y: 8)
        }
        .buttonStyle(PremiumPressButtonStyle())
        .accessibilityLabel("Review and clean")
    }

    private var nonRedundantInsightCards: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            supportCard(title: "Last Scan", value: lastScanText, iconName: "clock.fill")
            supportCard(title: "Best Next Step", value: bestNextStepText, iconName: "target")
            supportCard(title: "Storage Trend", value: storageTrendText, iconName: "chart.line.uptrend.xyaxis")
            supportCard(title: "Private by Design", value: "Nothing is deleted automatically.", iconName: "lock.fill")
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
        .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
        .padding(15)
        .memoryCard(cornerRadius: 24)
    }

    private func legendRow(color: Color, title: String, value: String) -> some View {
        HStack(spacing: 9) {
            Circle()
                .fill(color)
                .frame(width: 9, height: 9)
                .shadow(color: color.opacity(0.36), radius: 8)
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
            Spacer(minLength: 8)
            Text(value)
                .font(.subheadline.weight(.black))
                .foregroundStyle(AppPalette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .contentTransition(.numericText())
        }
    }

    private var videoCountText: String {
        let videoCluster = viewModel.reviewClusters.first { $0.kind == .videos }
        let count = videoCluster?.videoSummary.largeVideosFound ?? videoCluster?.itemCount ?? 0
        return count > 0 ? count.compactCountFormatted : "Not available"
    }

    private var cleanupOpportunityValue: String {
        viewModel.totalReclaimableMB > 0 ? viewModel.totalReclaimableMB.storageFormatted : "0 MB"
    }

    private var cleanupOpportunityProgress: Double {
        guard viewModel.totalReclaimableMB > 0 else { return 0.08 }
        return min(0.92, max(0.12, Double(viewModel.totalReclaimableMB) / 32000))
    }

    private var lastScanText: String {
        guard let lastScanDate = viewModel.lastScanDate else { return "Not scanned yet" }
        return lastScanDate.formatted(date: .abbreviated, time: .shortened)
    }

    private var storageTrendText: String {
        guard viewModel.lastScanDate != nil else { return "Track changes after your next scan." }
        return "Compare your cleanup wins after the next scan."
    }

    private var bestNextStepText: String {
        guard let cluster = viewModel.reviewClusters
            .filter({ !viewModel.reviewedClusterIDs.contains($0.id) && $0.reclaimableMB > 0 })
            .max(by: { $0.reclaimableMB < $1.reclaimableMB })
        else {
            return "Run a scan to find your next cleanup win."
        }
        return "Review \(cluster.title) first to target \(cluster.reclaimableMB.storageFormatted)."
    }

    private var horizontalPadding: CGFloat {
        UIDevice.current.userInterfaceIdiom == .pad ? 28 : 20
    }
}

private struct InsightMediaMetric: Identifiable, Hashable {
    let id: String
    let title: String
    let value: String
    let iconName: String
}
