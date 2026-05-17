import SwiftUI

struct ReviewQueueView: View {
    let viewModel: CleanerViewModel

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                header

                if viewModel.isScanning {
                    SectionLoadingCardView(title: "Preparing review queue", rowCount: 5, showsHeader: true, showsMetricPills: false)
                } else {
                    ForEach(viewModel.clusters) { cluster in
                        CleanerClusterCardView(cluster: cluster, isReviewed: viewModel.reviewedClusterIDs.contains(cluster.id)) {
                            viewModel.openReview(cluster)
                        }
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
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
                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    }
                }
            }
            .padding(.horizontal, horizontalPadding)
            .padding(.top, 10)
            .padding(.bottom, 112)
        }
        .scrollIndicators(.hidden)
        .animation(.snappy(duration: 0.28), value: viewModel.phase)
    }

    private var horizontalPadding: CGFloat {
        UIDevice.current.userInterfaceIdiom == .pad ? 28 : 20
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
