import SwiftUI

struct LoadingShimmerModifier: ViewModifier {
    @State private var phase: CGFloat = -0.8
    let isActive: Bool

    func body(content: Content) -> some View {
        content
            .overlay {
                if isActive {
                    GeometryReader { geometry in
                        LinearGradient(
                            colors: [
                                .clear,
                                .white.opacity(0.26),
                                AppPalette.electricMint.opacity(0.16),
                                .clear
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .frame(width: max(90, geometry.size.width * 0.52))
                        .rotationEffect(.degrees(10))
                        .offset(x: phase * (geometry.size.width + 140), y: 0)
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
        guard isActive else { return }
        phase = -0.8
        withAnimation(.linear(duration: 1.25).repeatForever(autoreverses: false)) {
            phase = 1.35
        }
    }
}

extension View {
    func loadingShimmer(isActive: Bool = true) -> some View {
        modifier(LoadingShimmerModifier(isActive: isActive))
    }
}
