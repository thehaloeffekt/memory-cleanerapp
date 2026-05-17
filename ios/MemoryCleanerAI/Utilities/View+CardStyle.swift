import SwiftUI

extension View {
    func memoryCard(cornerRadius: CGFloat = 28) -> some View {
        self
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(AppPalette.cardGradient)
                    .shadow(color: AppPalette.amberShadow.opacity(0.20), radius: 28, x: 0, y: 16)
                    .shadow(color: .black.opacity(0.66), radius: 24, x: 0, y: 18)
            }
            .overlay(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [AppPalette.border.opacity(0.90), AppPalette.divider.opacity(0.58), AppPalette.acid.opacity(0.16)],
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
                            colors: [AppPalette.primaryText.opacity(0.045), .clear],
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
            .background(AppPalette.elevatedBase.opacity(0.72), in: .rect(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [AppPalette.border.opacity(0.92), AppPalette.divider.opacity(0.52), AppPalette.acid.opacity(0.14)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .shadow(color: .black.opacity(0.34), radius: 14, y: 10)
    }

    @ViewBuilder
    func liquidNavigationSurface(cornerRadius: CGFloat = 28) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius, style: .continuous))
        } else {
            self
                .background(AppPalette.cardBase.opacity(0.86), in: .rect(cornerRadius: cornerRadius, style: .continuous))
        }
    }
}
