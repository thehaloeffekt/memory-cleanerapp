import SwiftUI

@main
struct MemoryCleanerAIApp: App {
    init() {
        RevenueCatConfigurationService.configure()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
