import SwiftUI

struct LoadingShimmerModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: CGFloat = -0.8
    let isActive: Bool

    func body(content: Content) -> some View {
        content
            .overlay {
                if isActive && !reduceMotion {
                    GeometryReader { geometry in
                        LinearGradient(
                            colors: [
                                .clear,
                                AppPalette.yellowGlow.opacity(0.16),
                                AppPalette.acid.opacity(0.24),
                                AppPalette.primaryText.opacity(0.08),
                                .clear
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .frame(width: max(90, geometry.size.width * 0.52))
                        .rotationEffect(.degrees(12))
                        .offset(x: phase * (geometry.size.width + 150), y: 0)
                        .blur(radius: 0.4)
                        .blendMode(.screen)
                    }
                    .allowsHitTesting(false)
                }
            }
            .clipped()
            .onAppear {
                startIfNeeded()
            }
            .onChange(of: isActive) { _, newValue in
                if newValue {
                    startIfNeeded()
                }
            }
    }

    private func startIfNeeded() {
        guard isActive && !reduceMotion else { return }
        phase = -0.8
        withAnimation(.linear(duration: 1.05).repeatForever(autoreverses: false)) {
            phase = 1.35
        }
    }
}

extension View {
    func loadingShimmer(isActive: Bool = true) -> some View {
        modifier(LoadingShimmerModifier(isActive: isActive))
    }
}
