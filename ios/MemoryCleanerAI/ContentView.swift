import SwiftUI

struct ContentView: View {
    @State private var viewModel = CleanerViewModel()
    @State private var didKickoffScan: Bool = false

    var body: some View {
        @Bindable var viewModel = viewModel

        NavigationStack(path: $viewModel.reviewPath) {
            ZStack {
                AmbientBackgroundView()

                VStack(spacing: 0) {
                    HeaderBarView(viewModel: viewModel)

                    selectedScreen
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .id(viewModel.selectedTab)
                        .transition(.opacity.combined(with: .scale(scale: 0.985, anchor: .center)))

                    BottomTabBarView(viewModel: viewModel)
                        .padding(.horizontal, tabBarHorizontalPadding)
                        .padding(.bottom, 10)
                }
                .animation(.snappy(duration: 0.22), value: viewModel.selectedTab)
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: CleanerCluster.self) { cluster in
                ReviewSheetView(cluster: reviewCluster(for: cluster), viewModel: viewModel)
            }
        }
        .tint(AppPalette.acid)
        .task {
            guard !didKickoffScan else { return }
            didKickoffScan = true
            await viewModel.prepareForLaunch()
        }
        .sensoryFeedback(.success, trigger: viewModel.pulseSeed)
        .sensoryFeedback(.selection, trigger: viewModel.selectedTab)
    }

    private var tabBarHorizontalPadding: CGFloat {
        UIDevice.current.userInterfaceIdiom == .pad ? 28 : 16
    }

    private func reviewCluster(for cluster: CleanerCluster) -> CleanerCluster {
        viewModel.clusters.first { $0.id == cluster.id } ?? cluster
    }

    @ViewBuilder
    private var selectedScreen: some View {
        switch viewModel.selectedTab {
        case .clean:
            DashboardView(viewModel: viewModel)
        case .review:
            ReviewQueueView(viewModel: viewModel)
        case .insights:
            InsightsView(viewModel: viewModel)
        case .protect:
            ProtectView(viewModel: viewModel)
        case .profile:
            ProfileSettingsView(viewModel: viewModel)
        }
    }
}

#Preview {
    ContentView()
}
