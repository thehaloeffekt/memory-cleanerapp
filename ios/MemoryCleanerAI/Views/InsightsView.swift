import SwiftUI

struct InsightsView: View {
    let viewModel: CleanerViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                insightHero
                ForEach(viewModel.insights) { insight in
                    insightRow(insight)
                }
                timelineCard
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 112)
        }
        .scrollIndicators(.hidden)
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

            HStack(spacing: 12) {
                pill("Photos", value: viewModel.snapshot.imageCount.compactCountFormatted)
                pill("Screens", value: viewModel.snapshot.screenshotCount.compactCountFormatted)
                pill("Used", value: viewModel.snapshot.estimatedStorageInMB.storageFormatted)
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
