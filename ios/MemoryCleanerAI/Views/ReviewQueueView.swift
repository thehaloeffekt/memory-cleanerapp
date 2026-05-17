import SwiftUI

struct ReviewQueueView: View {
    let viewModel: CleanerViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header

                ForEach(viewModel.clusters) { cluster in
                    CleanerClusterCardView(cluster: cluster, isReviewed: viewModel.reviewedClusterIDs.contains(cluster.id)) {
                        viewModel.openReview(cluster)
                    }
                }

                if viewModel.reviewedCount > 0 {
                    Button {
                        withAnimation(.snappy) {
                            viewModel.restoreDemo()
                        }
                    } label: {
                        Label("Restore demo queue", systemImage: "arrow.counterclockwise")
                            .font(.headline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                    }
                    .buttonStyle(.bordered)
                    .tint(AppPalette.electricMint)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 112)
        }
        .scrollIndicators(.hidden)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Review Queue")
                .font(.largeTitle.weight(.black))
                .foregroundStyle(.white)
            Text("Swipe-free, deliberate cleanup. Every group shows what AI would remove and what it recommends keeping.")
                .font(.subheadline)
                .foregroundStyle(AppPalette.mutedText)
            ProgressView(value: Double(viewModel.reviewedCount), total: Double(viewModel.clusters.count))
                .tint(AppPalette.electricMint)
        }
        .padding(18)
        .memoryCard(cornerRadius: 28)
    }
}
