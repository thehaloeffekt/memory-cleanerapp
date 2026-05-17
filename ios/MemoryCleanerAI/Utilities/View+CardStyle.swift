import SwiftUI

extension View {
    func memoryCard(cornerRadius: CGFloat = 28) -> some View {
        self
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(AppPalette.cardGradient)
                    .background(.ultraThinMaterial, in: .rect(cornerRadius: cornerRadius, style: .continuous))
                    .shadow(color: AppPalette.electricBlue.opacity(0.16), radius: 28, x: 0, y: 18)
                    .shadow(color: .black.opacity(0.30), radius: 18, x: 0, y: 12)
            }
            .overlay(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [AppPalette.brightStroke, .white.opacity(0.06), AppPalette.electricBlue.opacity(0.18)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .clipShape(.rect(cornerRadius: cornerRadius, style: .continuous))
    }

    func premiumGlassControl(cornerRadius: CGFloat = 22) -> some View {
        self
            .background(.white.opacity(0.10), in: .rect(cornerRadius: cornerRadius, style: .continuous))
            .background(.ultraThinMaterial, in: .rect(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(AppPalette.stroke, lineWidth: 1)
            }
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
