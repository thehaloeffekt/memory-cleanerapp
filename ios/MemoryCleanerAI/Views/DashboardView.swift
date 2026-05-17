import SwiftUI

struct DashboardView: View {
    let viewModel: CleanerViewModel

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 18) {
                heroCard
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
            ZStack {
                StorageRingView(
                    progress: viewModel.isScanning ? viewModel.scanProgress : viewModel.storageUsageProgress,
                    lineWidth: 18,
                    size: 198,
                    tint: viewModel.phase == .cleaned ? AppPalette.acid : AppPalette.electricMint
                )

                VStack(spacing: 8) {
                    Image(systemName: viewModel.phase == .cleaned ? "checkmark.seal.fill" : "wand.and.sparkles")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(AppPalette.electricMint)
                        .symbolEffect(.pulse, value: viewModel.pulseSeed)

                    Text(heroValue)
                        .font(.system(size: 42, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())

                    Text(heroCaption)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppPalette.mutedText)
                        .multilineTextAlignment(.center)
                }
                .frame(width: 150)
            }
            .padding(.top, 8)

            VStack(spacing: 12) {
                Button {
                    Task { await viewModel.startSmartScan() }
                } label: {
                    Label(buttonTitle, systemImage: viewModel.isScanning ? "waveform.path.ecg" : "sparkles")
                        .font(.headline.weight(.black))
                        .frame(maxWidth: .infinity)
                        .frame(height: 58)
                        .foregroundStyle(AppPalette.ink)
                        .background(AppPalette.electricMint, in: .rect(cornerRadius: 22, style: .continuous))
                        .shadow(color: AppPalette.electricMint.opacity(0.35), radius: 22, y: 12)
                }
                .disabled(viewModel.isScanning)

                Text(viewModel.access.displayMessage)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.white.opacity(0.58))
                    .multilineTextAlignment(.center)
            }
        }
        .padding(22)
        .memoryCard(cornerRadius: 36)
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
                        .font(.title3.weight(.black))
                        .foregroundStyle(.white)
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
                        .foregroundStyle(AppPalette.electricMint)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.white.opacity(0.08), in: .capsule)
                }
            }

            if viewModel.isScanning {
                SectionLoadingCardView(title: "Building AI cleanup plan", rowCount: 3, showsHeader: false, showsMetricPills: false)
            } else {
                ForEach(viewModel.clusters.prefix(3)) { cluster in
                    CleanerClusterCardView(cluster: cluster, isReviewed: viewModel.reviewedClusterIDs.contains(cluster.id)) {
                        viewModel.openReview(cluster)
                    }
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
        }
    }

    private var privacyNote: some View {
        HStack(spacing: 12) {
            Image(systemName: "lock.doc.fill")
                .font(.title2)
                .foregroundStyle(AppPalette.acid)
                .frame(width: 42, height: 42)
                .background(.white.opacity(0.08), in: .circle)

            VStack(alignment: .leading, spacing: 3) {
                Text("On-device review")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                Text("Photos stay in your library. Memory Cleaner AI only prepares safe review queues.")
                    .font(.caption)
                    .foregroundStyle(AppPalette.mutedText)
            }
        }
        .padding(16)
        .memoryCard(cornerRadius: 24)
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

    private func statPill(_ title: String, value: String, icon: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.headline)
                .foregroundStyle(AppPalette.electricMint)
            Text(value)
                .font(.headline.weight(.black))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(AppPalette.mutedText)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .memoryCard(cornerRadius: 22)
    }
}
