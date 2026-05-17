import SwiftUI

struct ContentView: View {
    @State private var viewModel = CleanerViewModel()
    @State private var didKickoffScan: Bool = false

    var body: some View {
        @Bindable var viewModel = viewModel

        NavigationStack {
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
        }
        .tint(AppPalette.acid)
        .sheet(item: $viewModel.selectedCluster) { cluster in
            ReviewSheetView(cluster: cluster, viewModel: viewModel)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationContentInteraction(.scrolls)
        }
        .task {
            guard !didKickoffScan else { return }
            didKickoffScan = true
            viewModel.refreshAccess()
            if viewModel.access.canRead {
                await viewModel.startSmartScan()
            }
        }
        .sensoryFeedback(.success, trigger: viewModel.pulseSeed)
        .sensoryFeedback(.selection, trigger: viewModel.selectedTab)
    }

    private var tabBarHorizontalPadding: CGFloat {
        UIDevice.current.userInterfaceIdiom == .pad ? 28 : 16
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
