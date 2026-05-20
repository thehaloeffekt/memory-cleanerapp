import SwiftUI

struct ContentView: View {
    @State private var viewModel = CleanerViewModel()
    @State private var storeViewModel = StoreViewModel()
    @State private var adGate = AdMobLoadGateService.shared
    @State private var didStartLaunchFlow: Bool = false
    @State private var startupState: StartupFlowState = .splash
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
            updateAdGateState()
            await runStartupFlow()
        }
        .task(id: adGateStateToken) {
            updateAdGateState()
        }
        .sensoryFeedback(.success, trigger: viewModel.pulseSeed)
        .sensoryFeedback(.selection, trigger: viewModel.selectedTab)
        .alert(item: storeAlertBinding) { alert in
            Alert(title: Text(alert.title), message: Text(alert.message), dismissButton: .default(Text("OK")))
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

    private var storeAlertBinding: Binding<StoreAlert?> {
        Binding(
            get: { storeViewModel.alert },
            set: { storeViewModel.alert = $0 }
        )
    }

    private var adGateStateToken: String {
        [
            startupState == .app ? "app" : "pre-app",
            viewModel.selectedTab.rawValue,
            viewModel.phase.rawValue,
            viewModel.reviewPath.isEmpty ? "no-review" : "review-open",
            storeViewModel.hasLoadedCustomerInfo ? "store-loaded" : "store-loading",
            storeViewModel.isAdFreeUser ? "ad-free" : "free"
        ].joined(separator: "|")
    }

    private func updateAdGateState() {
        adGate.update(
            appIsReady: startupState == .app,
            dashboardVisible: startupState == .app && viewModel.selectedTab == .clean,
            initialScanComplete: !viewModel.isScanning,
            revenueCatLoaded: storeViewModel.hasLoadedCustomerInfo,
            isAdFreeUser: storeViewModel.isAdFreeUser,
            isSensitiveFlowActive: !viewModel.reviewPath.isEmpty
        )
    }

    private func runStartupFlow() async {
        await viewModel.prepareForLaunch()
        try? await Task.sleep(for: .seconds(2.35))

        switch viewModel.permissionNeedForLaunch(hasCompletedPermissionOnboarding: didCompletePermissionOnboarding) {
        case .onboarding:
            withAnimation(.smooth(duration: 0.42)) {
                startupState = .permissionOnboarding
            }
        case .dashboard:
            withAnimation(.smooth(duration: 0.42)) {
                startupState = .app
            }
            Task {
                await viewModel.startStartupScanIfPossible()
                updateAdGateState()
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
            updateAdGateState()
            await viewModel.startStartupScanIfPossible()
            updateAdGateState()
        }
    }

    private func continueWithoutPermissions() {
        didCompletePermissionOnboarding = true
        withAnimation(.smooth(duration: 0.38)) {
            startupState = .app
        }
        updateAdGateState()
        Task {
            await viewModel.startStartupScanIfPossible()
            updateAdGateState()
        }
    }

    @ViewBuilder
    private var selectedScreen: some View {
        switch viewModel.selectedTab {
        case .clean:
            DashboardView(viewModel: viewModel, store: storeViewModel)
        case .review:
            ReviewQueueView(viewModel: viewModel, store: storeViewModel)
        case .insights:
            InsightsView(viewModel: viewModel, store: storeViewModel)
        case .protect:
            ProtectView(viewModel: viewModel)
        case .profile:
            ProfileSettingsView(viewModel: viewModel, store: storeViewModel)
        }
    }
}

#Preview {
    ContentView()
}
