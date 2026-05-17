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
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(heroCaption)
                        .font(.caption.weight(.black))
                        .kerning(1.2)
                        .textCase(.uppercase)
                        .foregroundStyle(AppPalette.acid)

                    Text(heroValue)
                        .font(.system(.largeTitle, weight: .black).width(.compressed))
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())
                        .minimumScaleFactor(0.78)

                    Text(viewModel.access.displayMessage)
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
                        size: 112,
                        tint: viewModel.phase == .cleaned ? AppPalette.acid : AppPalette.electricBlue
                    )

                    Image(systemName: viewModel.phase == .cleaned ? "checkmark.seal.fill" : "wand.and.sparkles")
                        .font(.title2.weight(.black))
                        .foregroundStyle(AppPalette.acid)
                        .symbolEffect(.pulse, value: viewModel.pulseSeed)
                }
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
                    .overlay {
                        RoundedRectangle(cornerRadius: 29, style: .continuous)
                            .stroke(.white.opacity(0.45), lineWidth: 1)
                    }
                    .shadow(color: AppPalette.acid.opacity(0.34), radius: 24, y: 14)
            }
            .buttonStyle(.plain)
            .disabled(viewModel.isScanning)
            .scaleEffect(viewModel.isScanning ? 0.99 : 1)
        }
        .padding(22)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(AppPalette.acid.opacity(0.22))
                .frame(width: 170, height: 170)
                .blur(radius: 38)
                .offset(x: 54, y: -62)
        }
        .memoryCard(cornerRadius: 38)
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
                        .foregroundStyle(AppPalette.acid)
                        .frame(minHeight: 44)
                        .padding(.horizontal, 14)
                        .background(.white.opacity(0.08), in: .capsule)
                        .overlay {
                            Capsule().stroke(AppPalette.stroke, lineWidth: 1)
                        }
                }
                .buttonStyle(.plain)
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
                .font(.title2.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 46, height: 46)
                .background(AppPalette.actionGradient, in: .circle)
                .shadow(color: AppPalette.acid.opacity(0.28), radius: 14, y: 8)

            VStack(alignment: .leading, spacing: 3) {
                Text("On-device review")
                    .font(.headline.weight(.black))
                    .foregroundStyle(.white)
                Text("Photos stay in your library. Memory Cleaner AI only prepares safe review queues.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
            }
        }
        .padding(16)
        .memoryCard(cornerRadius: 26)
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
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(width: 34, height: 34)
                .background(.white.opacity(0.08), in: .circle)
            Text(value)
                .font(.system(.headline, weight: .black).width(.condensed))
                .foregroundStyle(.white)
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
