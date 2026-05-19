import SwiftUI

struct InsightsView: View {
    let viewModel: CleanerViewModel
    @State private var deviceStorage: DeviceStorageSnapshot = .unavailable

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 18) {
                deviceOverviewCard
                deviceStatGrid
                cleanupOpportunityCard
                insightHero
                if viewModel.isScanning {
                    SectionLoadingCardView(title: "Analyzing storage map", rowCount: 4, showsHeader: true, showsMetricPills: false)
                } else {
                    ForEach(Array(viewModel.insights.enumerated()), id: \.element.id) { index, insight in
                        insightRow(insight)
                            .contentReveal(delay: min(0.10, Double(index) * 0.025))
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }
                timelineCard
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

    private var deviceOverviewCard: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Device Overview")
                        .font(.caption.weight(.black))
                        .kerning(1.2)
                        .textCase(.uppercase)
                        .foregroundStyle(AppPalette.acid)
                    Text("Your Device")
                        .font(.system(size: 40, weight: .black, design: .rounded).width(.compressed))
                        .foregroundStyle(AppPalette.primaryText)
                        .minimumScaleFactor(0.72)
                    Text("Current storage status for your device")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineSpacing(2)
                }

                Spacer(minLength: 12)

                storageHealthBadge
            }

            HStack(alignment: .center, spacing: 20) {
                deviceIllustration
                    .frame(width: 118, height: 172)
                    .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(deviceStorage.deviceName)
                            .font(.system(.title3, weight: .black).width(.compressed))
                            .foregroundStyle(AppPalette.primaryText)
                            .lineLimit(2)
                            .minimumScaleFactor(0.76)
                        Text(deviceStorage.storageSummaryText)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(AppPalette.mutedText)
                    }

                    storageUsageRing

                    storageLegend
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            storageBar

            HStack(spacing: 10) {
                compactStorageMetric(title: "Total Storage", value: deviceStorage.totalText)
                compactStorageMetric(title: "Used", value: deviceStorage.usedText)
                compactStorageMetric(title: "Available", value: deviceStorage.availableText)
            }
        }
        .padding(20)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(AppPalette.acid.opacity(0.22))
                .frame(width: 220, height: 220)
                .blur(radius: 44)
                .offset(x: 78, y: -82)
        }
        .background(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 80, style: .continuous)
                .fill(AppPalette.yellowGlow.opacity(0.14))
                .frame(width: 190, height: 92)
                .rotationEffect(.degrees(14))
                .blur(radius: 34)
                .offset(x: -54, y: 46)
        }
        .memoryCard(cornerRadius: 36)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Device Overview. Device \(deviceStorage.deviceName). Total storage \(deviceStorage.totalText). Used storage \(deviceStorage.usedText). Available storage \(deviceStorage.availableText).")
    }

    private var deviceStatGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            deviceStatCard(title: "Device Model", value: deviceStorage.deviceName, icon: "iphone.gen3")
            deviceStatCard(title: "Total Storage", value: deviceStorage.totalText, icon: "externaldrive.fill")
            deviceStatCard(title: "Used Storage", value: deviceStorage.usedText, icon: "chart.pie.fill")
            deviceStatCard(title: "Free Storage", value: deviceStorage.availableText, icon: "internaldrive.fill")
            deviceStatCard(title: "Used", value: deviceStorage.usedPercentText, icon: "gauge.with.dots.needle.67percent")
            deviceStatCard(title: "Free", value: deviceStorage.freePercentText, icon: "sparkles")
        }
    }

    private var cleanupOpportunityCard: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "wand.and.stars")
                .font(.title3.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 50, height: 50)
                .background(AppPalette.actionGradient, in: .rect(cornerRadius: 18, style: .continuous))
                .shadow(color: AppPalette.acid.opacity(0.24), radius: 14, y: 8)

            VStack(alignment: .leading, spacing: 7) {
                Text("Cleanup Opportunity")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Text(cleanupOpportunityText)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineSpacing(2)
                Text("Last Scan: \(lastScanText)")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.acid.opacity(0.88))
            }

            Spacer(minLength: 0)
        }
        .padding(16)
        .memoryCard(cornerRadius: 28)
    }

    private var insightHero: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Storage Map")
                        .font(.system(size: 42, weight: .black, design: .rounded).width(.compressed))
                        .foregroundStyle(AppPalette.primaryText)
                    Text("Your photo library is the fastest place to recover space.")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineSpacing(2)
                }
                Spacer()
                StorageRingView(progress: viewModel.storageUsageProgress, lineWidth: 10, size: 78, tint: AppPalette.acid)
            }

            if viewModel.isScanning {
                HStack(spacing: 12) {
                    loadingPill(width: 74)
                    loadingPill(width: 88)
                    loadingPill(width: 78)
                }
                .loadingShimmer()
            } else {
                HStack(spacing: 12) {
                    pill("Photos", value: viewModel.snapshot.imageCount.compactCountFormatted)
                    pill("Screens", value: viewModel.snapshot.screenshotCount.compactCountFormatted)
                    pill("Used", value: viewModel.snapshot.estimatedStorageInMB.storageFormatted)
                }
                .transition(.opacity.combined(with: .scale(scale: 0.98)))
            }
        }
        .padding(20)
        .background(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: 90, style: .continuous)
                .fill(AppPalette.acid.opacity(0.23))
                .frame(width: 210, height: 118)
                .rotationEffect(.degrees(-18))
                .blur(radius: 28)
                .offset(x: 64, y: -42)
        }
        .memoryCard(cornerRadius: 34)
    }

    private var storageHealthBadge: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(AppPalette.acid)
                .frame(width: 7, height: 7)
                .shadow(color: AppPalette.acid.opacity(0.58), radius: 8)
            Text(deviceStorage.storageHealthTitle)
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .background(AppPalette.elevatedBase.opacity(0.72), in: .capsule)
        .overlay {
            Capsule()
                .stroke(AppPalette.acid.opacity(0.28), lineWidth: 1)
        }
    }

    private var deviceIllustration: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [AppPalette.primaryText.opacity(0.12), AppPalette.elevatedBase.opacity(0.95), AppPalette.background.opacity(0.92)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 32, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [AppPalette.primaryText.opacity(0.28), AppPalette.border.opacity(0.84), AppPalette.acid.opacity(0.26)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.3
                        )
                }
                .shadow(color: AppPalette.acid.opacity(0.20), radius: 22, y: 12)
                .shadow(color: .black.opacity(0.52), radius: 20, y: 16)

            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(AppPalette.void.opacity(0.84))
                .padding(9)
                .overlay(alignment: .top) {
                    Capsule()
                        .fill(AppPalette.primaryText.opacity(0.18))
                        .frame(width: 38, height: 5)
                        .padding(.top, 16)
                }
                .overlay(alignment: .center) {
                    VStack(spacing: 10) {
                        Image(systemName: "sparkles")
                            .font(.title2.weight(.black))
                            .foregroundStyle(AppPalette.acid)
                            .shadow(color: AppPalette.acid.opacity(0.58), radius: 12)
                        Text(deviceStorage.usedPercentText)
                            .font(.system(.title2, weight: .black).width(.compressed))
                            .foregroundStyle(AppPalette.primaryText)
                        Text("Used")
                            .font(.caption2.weight(.black))
                            .foregroundStyle(AppPalette.mutedText)
                    }
                    .padding(.top, 12)
                }

            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(AppPalette.acid.opacity(0.80))
                .frame(width: 28, height: 3)
                .offset(y: 71)
        }
    }

    private var storageUsageRing: some View {
        ZStack {
            StorageRingView(progress: deviceStorage.usedFraction ?? 0, lineWidth: 10, size: 92, tint: AppPalette.acid)
            VStack(spacing: 2) {
                Text(deviceStorage.usedPercentText)
                    .font(.system(.title3, weight: .black).width(.compressed))
                    .foregroundStyle(AppPalette.primaryText)
                    .contentTransition(.numericText())
                Text("Used")
                    .font(.caption2.weight(.black))
                    .foregroundStyle(AppPalette.mutedText)
            }
        }
    }

    private var storageLegend: some View {
        VStack(alignment: .leading, spacing: 8) {
            legendRow(color: AppPalette.acid, title: "Used Storage", value: deviceStorage.usedText)
            legendRow(color: AppPalette.mutedIcon.opacity(0.64), title: "Available", value: deviceStorage.availableText)
        }
    }

    private var storageBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(AppPalette.elevatedBase.opacity(0.84))
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(AppPalette.actionGradient)
                        .frame(width: max(8, proxy.size.width * CGFloat(deviceStorage.usedFraction ?? 0)))
                        .shadow(color: AppPalette.acid.opacity(0.34), radius: 12, y: 4)
                }
            }
            .frame(height: 13)
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(AppPalette.border.opacity(0.68), lineWidth: 1)
            }

            HStack {
                Text("Used \(deviceStorage.usedPercentText)")
                Spacer()
                Text("Free \(deviceStorage.freePercentText)")
            }
            .font(.caption2.weight(.black))
            .foregroundStyle(AppPalette.mutedText)
        }
    }

    private func legendRow(color: Color, title: String, value: String) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppPalette.mutedText)
            Spacer(minLength: 6)
            Text(value)
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }

    private func compactStorageMetric(title: String, value: String) -> some View {
        VStack(spacing: 5) {
            Text(value)
                .font(.system(.subheadline, weight: .black).width(.condensed))
                .foregroundStyle(AppPalette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.62)
            Text(title)
                .font(.caption2.weight(.black))
                .foregroundStyle(AppPalette.mutedText)
                .lineLimit(1)
                .minimumScaleFactor(0.74)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 8)
        .premiumGlassControl(cornerRadius: 19)
    }

    private func deviceStatCard(title: String, value: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(width: 34, height: 34)
                .background(AppPalette.acid.opacity(0.12), in: .rect(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(AppPalette.acid.opacity(0.18), lineWidth: 1)
                }

            VStack(alignment: .leading, spacing: 4) {
                Text(value)
                    .font(.system(.headline, weight: .black).width(.condensed))
                    .foregroundStyle(AppPalette.primaryText)
                    .lineLimit(2)
                    .minimumScaleFactor(0.70)
                Text(title)
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(15)
        .memoryCard(cornerRadius: 24)
    }

    private var cleanupOpportunityText: String {
        guard viewModel.totalReclaimableMB > 0 else {
            return "Run a scan to see how much space Memory Cleaner AI can help you reclaim."
        }
        return "You can potentially free \(viewModel.totalReclaimableMB.storageFormatted) by reviewing your highest-impact cleanup categories."
    }

    private var lastScanText: String {
        guard let lastScanDate = viewModel.lastScanDate else { return "Not scanned yet" }
        return lastScanDate.formatted(date: .abbreviated, time: .shortened)
    }

    private var timelineCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Cleaner rhythm")
                .font(.system(.title3, weight: .black).width(.compressed))
                .foregroundStyle(AppPalette.primaryText)
            ForEach(["Today: Review duplicate saves", "Friday: Clear screenshots", "Monthly: Inspect large videos"], id: \.self) { item in
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(AppPalette.acid.opacity(0.18))
                            .frame(width: 22, height: 22)
                        Circle()
                            .fill(AppPalette.acid)
                            .frame(width: 8, height: 8)
                            .shadow(color: AppPalette.acid.opacity(0.45), radius: 8)
                    }
                    Text(item)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppPalette.primaryText.opacity(0.86))
                    Spacer()
                }
            }
        }
        .padding(18)
        .memoryCard(cornerRadius: 28)
    }

    private func insightRow(_ insight: StorageInsight) -> some View {
        HStack(spacing: 14) {
            Image(systemName: insight.symbolName)
                .font(.title3.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 50, height: 50)
                .background(AppPalette.actionGradient, in: .rect(cornerRadius: 18, style: .continuous))
                .shadow(color: AppPalette.acid.opacity(0.24), radius: 14, y: 8)

            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text(insight.title)
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                    Spacer()
                    Text(insight.value)
                        .font(.system(.headline, weight: .black).width(.condensed))
                        .foregroundStyle(AppPalette.acid)
                }
                ProgressView(value: insight.progress)
                    .tint(AppPalette.acid)
                    .scaleEffect(x: 1, y: 1.15, anchor: .center)
                    .shadow(color: AppPalette.acid.opacity(0.22), radius: 8)
                    .animation(.smooth(duration: 0.32), value: insight.progress)
                Text(insight.caption)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
            }
        }
        .padding(16)
        .memoryCard(cornerRadius: 26)
    }

    private var horizontalPadding: CGFloat {
        UIDevice.current.userInterfaceIdiom == .pad ? 28 : 20
    }

    private func loadingPill(width: CGFloat) -> some View {
        VStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(AppPalette.mutedIcon.opacity(0.36))
                .frame(width: width, height: 14)
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(AppPalette.acid.opacity(0.16))
                .frame(width: 46, height: 9)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .premiumGlassControl(cornerRadius: 19)
    }

    private func pill(_ title: String, value: String) -> some View {
        VStack(spacing: 4) {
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
        .padding(.vertical, 12)
        .premiumGlassControl(cornerRadius: 19)
    }
}
