import Foundation

nonisolated enum StartupFlowState: Sendable {
    case splash
    case permissionOnboarding
    case app
}
