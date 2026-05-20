import SwiftUI

struct ContentView: View {
    @State private var viewModel = CleanerViewModel()
    @State private var purchaseManager = StoreKitPurchaseManager()
    @State private var didStartLaunchFlow: Bool = false
    @State private var startupState: StartupFlowState = .splash
    @State private var isShowingAdFreeStore: Bool = false
    @AppStorage("memoryCleanerAI.didCompletePermissionOnboarding") private var didCompletePermissionOnboarding: Bool = false

    var body: some View {
        ZStack {
            mainAppContent
                .opacity(startupState == .app ? 1 : 0)
                .allowsHitTesting(startupState == .app)

            if startupState == .splash {
                StartupSplashView()
                    .transition(.opacity.combined(with: .scale(scale: 1.015)))
            }

            if startupState == .permissionOnboarding {
                PermissionOnboardingView(
                    photoAccess: viewModel.access,
                    contactAccess: viewModel.contactAccess,
                    onContinue: beginPermissionRequest,
                    onSkip: continueWithoutPermissions
                )
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .tint(AppPalette.acid)
        .task {
            guard !didStartLaunchFlow else { return }
            didStartLaunchFlow = true
            await runStartupFlow()
        }
        .sensoryFeedback(.success, trigger: viewModel.pulseSeed)
        .sensoryFeedback(.selection, trigger: viewModel.selectedTab)
        .fullScreenCover(isPresented: $isShowingAdFreeStore) {
            StoreKitAdFreePaywallView(purchaseManager: purchaseManager) {
                isShowingAdFreeStore = false
            }
        }
    }

    private var mainAppContent: some View {
        @Bindable var viewModel = viewModel

        return NavigationStack(path: $viewModel.reviewPath) {
            ZStack {
                AmbientBackgroundView()

                VStack(spacing: 0) {
                    HeaderBarView(viewModel: viewModel)

                    selectedScreen
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
    }

    private var tabBarHorizontalPadding: CGFloat {
        UIDevice.current.userInterfaceIdiom == .pad ? 28 : 16
    }

    private func reviewCluster(for cluster: CleanerCluster) -> CleanerCluster {
        viewModel.reviewClusters.first { $0.id == cluster.id } ?? cluster
    }

    private func runStartupFlow() async {
        await viewModel.prepareForLaunch()
        try? await Task.sleep(for: .seconds(1.45))

        switch viewModel.permissionNeedForLaunch(hasCompletedPermissionOnboarding: didCompletePermissionOnboarding) {
        case .onboarding:
            withAnimation(.smooth(duration: 0.42)) {
                startupState = .permissionOnboarding
            }
        case .dashboard:
            withAnimation(.smooth(duration: 0.42)) {
                startupState = .app
            }
        }
    }

    private func beginPermissionRequest() {
        Task {
            await viewModel.requestStartupPermissions()
            didCompletePermissionOnboarding = true
            withAnimation(.smooth(duration: 0.38)) {
                startupState = .app
            }
        }
    }

    private func continueWithoutPermissions() {
        didCompletePermissionOnboarding = true
        withAnimation(.smooth(duration: 0.38)) {
            startupState = .app
        }

    }

    @ViewBuilder
    private var selectedScreen: some View {
        switch viewModel.selectedTab {
        case .clean:
            DashboardView(
                viewModel: viewModel,
                purchaseManager: purchaseManager,
                isAppFullyOpen: startupState == .app,
                isPaywallPresented: isShowingAdFreeStore,
                onShowAdFree: { isShowingAdFreeStore = true }
            )
        case .review:
            ReviewQueueView(viewModel: viewModel)
        case .insights:
            InsightsView(viewModel: viewModel)
        case .protect:
            ProtectView(viewModel: viewModel)
        case .profile:
            ProfileSettingsView(viewModel: viewModel, purchaseManager: purchaseManager)
        }
    }
}

#Preview {
    ContentView()
}
