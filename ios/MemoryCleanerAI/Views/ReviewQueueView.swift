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
                    ForEach(Array(viewModel.clusters.enumerated()), id: \.element.id) { index, cluster in
                        CleanerClusterCardView(cluster: cluster, isReviewed: viewModel.reviewedClusterIDs.contains(cluster.id)) {
                            viewModel.openReview(cluster)
                        }
                        .equatable()
                        .contentReveal(delay: min(0.12, Double(index) * 0.025))
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }

                    if viewModel.reviewedCount > 0 {
                        Button {
                            withAnimation(.snappy) {
                                viewModel.restoreDemo()
                            }
                        } label: {
                            Label("Restore demo queue", systemImage: "arrow.counterclockwise")
                                .font(.headline.weight(.black))
                                .frame(maxWidth: .infinity)
                                .frame(height: 54)
                                .foregroundStyle(AppPalette.acid)
                                .premiumGlassControl(cornerRadius: 27)
                        }
                        .buttonStyle(PremiumPressButtonStyle())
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
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Review Queue")
                        .font(.system(size: 42, weight: .black, design: .rounded).width(.compressed))
                        .foregroundStyle(AppPalette.primaryText)
                    Text("Swipe-free, deliberate cleanup. Every group shows what AI would remove and what it recommends keeping.")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineSpacing(2)
                }
                Spacer()
                Text("\(viewModel.reviewedCount)/\(viewModel.clusters.count)")
                    .font(.system(.headline, weight: .black).width(.condensed))
                    .foregroundStyle(AppPalette.ink)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(AppPalette.actionGradient, in: .capsule)
                    .shadow(color: AppPalette.acid.opacity(0.28), radius: 14, y: 8)
            }

            ProgressView(value: Double(viewModel.reviewedCount), total: Double(viewModel.clusters.count))
                .tint(AppPalette.acid)
                .scaleEffect(x: 1, y: 1.18, anchor: .center)
                .shadow(color: AppPalette.acid.opacity(0.25), radius: 8)
                .animation(.smooth(duration: 0.28), value: viewModel.reviewedCount)
        }
        .padding(20)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(AppPalette.acid.opacity(0.23))
                .frame(width: 160, height: 160)
                .blur(radius: 34)
                .offset(x: 64, y: -66)
        }
        .memoryCard(cornerRadius: 32)
    }
}
