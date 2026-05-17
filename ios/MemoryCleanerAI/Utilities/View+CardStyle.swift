import SwiftUI

extension View {
    func memoryCard(cornerRadius: CGFloat = 28) -> some View {
        self
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(AppPalette.cardGradient)
                    .background(.ultraThinMaterial, in: .rect(cornerRadius: cornerRadius, style: .continuous))
                    .shadow(color: AppPalette.acid.opacity(0.13), radius: 30, x: 0, y: 18)
                    .shadow(color: .black.opacity(0.58), radius: 22, x: 0, y: 16)
            }
            .overlay(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [AppPalette.brightStroke, .white.opacity(0.055), AppPalette.acid.opacity(0.10)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .overlay(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [.white.opacity(0.075), .clear],
                            startPoint: .topLeading,
                            endPoint: .center
                        )
                    )
                    .allowsHitTesting(false)
            }
            .clipShape(.rect(cornerRadius: cornerRadius, style: .continuous))
    }

    func premiumGlassControl(cornerRadius: CGFloat = 22) -> some View {
        self
            .background(.white.opacity(0.070), in: .rect(cornerRadius: cornerRadius, style: .continuous))
            .background(.ultraThinMaterial, in: .rect(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [AppPalette.brightStroke.opacity(0.70), .white.opacity(0.055), .black.opacity(0.18)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .shadow(color: .black.opacity(0.25), radius: 14, y: 10)
    }

    @ViewBuilder
    func liquidNavigationSurface(cornerRadius: CGFloat = 28) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius, style: .continuous))
        } else {
            self
                .background(.ultraThinMaterial, in: .rect(cornerRadius: cornerRadius, style: .continuous))
        }
    }
}
