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
                    ForEach(viewModel.insights) { insight in
                        insightRow(insight)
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
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Storage Map")
                        .font(.largeTitle.weight(.black))
                        .foregroundStyle(.white)
                    Text("Your photo library is the fastest place to recover space.")
                        .font(.subheadline)
                        .foregroundStyle(AppPalette.mutedText)
                }
                Spacer()
                StorageRingView(progress: viewModel.storageUsageProgress, lineWidth: 10, size: 76, tint: AppPalette.acid)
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
        .padding(18)
        .memoryCard(cornerRadius: 30)
    }

    private var timelineCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Cleaner rhythm")
                .font(.title3.weight(.black))
                .foregroundStyle(.white)
            ForEach(["Today: Review duplicate saves", "Friday: Clear screenshots", "Monthly: Inspect large videos"], id: \.self) { item in
                HStack(spacing: 12) {
                    Circle()
                        .fill(AppPalette.electricMint)
                        .frame(width: 9, height: 9)
                    Text(item)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.82))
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
                .font(.title3.weight(.bold))
                .foregroundStyle(AppPalette.electricMint)
                .frame(width: 48, height: 48)
                .background(.white.opacity(0.08), in: .rect(cornerRadius: 16, style: .continuous))

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(insight.title)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                    Spacer()
                    Text(insight.value)
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.electricMint)
                }
                ProgressView(value: insight.progress)
                    .tint(AppPalette.electricMint)
                Text(insight.caption)
                    .font(.caption)
                    .foregroundStyle(AppPalette.mutedText)
            }
        }
        .padding(16)
        .memoryCard(cornerRadius: 24)
    }

    private var horizontalPadding: CGFloat {
        UIDevice.current.userInterfaceIdiom == .pad ? 28 : 20
    }

    private func loadingPill(width: CGFloat) -> some View {
        VStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(.white.opacity(0.18))
                .frame(width: width, height: 14)
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(.white.opacity(0.10))
                .frame(width: 46, height: 9)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(.white.opacity(0.08), in: .rect(cornerRadius: 18, style: .continuous))
    }

    private func pill(_ title: String, value: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.headline.weight(.black))
                .foregroundStyle(.white)
            Text(title)
                .font(.caption2.weight(.bold))
                .foregroundStyle(AppPalette.mutedText)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(.white.opacity(0.08), in: .rect(cornerRadius: 18, style: .continuous))
    }
}
