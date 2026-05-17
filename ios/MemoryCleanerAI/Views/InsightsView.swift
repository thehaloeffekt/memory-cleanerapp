import SwiftUI

struct InsightsView: View {
    let viewModel: CleanerViewModel

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 18) {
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
