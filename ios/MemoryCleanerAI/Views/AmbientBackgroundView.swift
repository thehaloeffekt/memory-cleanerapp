import SwiftUI

struct AmbientBackgroundView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    AppPalette.deepBackground,
                    AppPalette.background,
                    AppPalette.amberShadow.opacity(0.42)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [AppPalette.acid.opacity(0.16), .clear],
                center: .topTrailing,
                startRadius: 18,
                endRadius: 380
            )
            .ignoresSafeArea()
            .blendMode(.screen)

            RadialGradient(
                colors: [AppPalette.primaryText.opacity(0.035), .clear],
                center: .topLeading,
                startRadius: 10,
                endRadius: 320
            )
            .ignoresSafeArea()
            .blendMode(.softLight)

            RadialGradient(
                colors: [AppPalette.yellowGlow.opacity(0.14), .clear],
                center: .bottomLeading,
                startRadius: 24,
                endRadius: 360
            )
            .ignoresSafeArea()
            .blendMode(.screen)

            LinearGradient(
                colors: [.black.opacity(0.10), .black.opacity(0.42), .black.opacity(0.90)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            GeometryReader { geometry in
                ZStack {
                    capsuleBand(width: geometry.size.width * 0.88, height: geometry.size.height * 0.13)
                        .rotationEffect(.degrees(-21))
                        .offset(x: -geometry.size.width * 0.36, y: -geometry.size.height * 0.17)
                    capsuleBand(width: geometry.size.width * 0.96, height: geometry.size.height * 0.12)
                        .rotationEffect(.degrees(14))
                        .offset(x: geometry.size.width * 0.24, y: geometry.size.height * 0.10)
                    capsuleBand(width: geometry.size.width * 0.74, height: geometry.size.height * 0.10)
                        .rotationEffect(.degrees(-18))
                        .offset(x: -geometry.size.width * 0.18, y: geometry.size.height * 0.38)
                }
                .opacity(0.24)
                .blur(radius: 1.2)
                .allowsHitTesting(false)
            }
        }
    }

    private func capsuleBand(width: CGFloat, height: CGFloat) -> some View {
        Capsule()
            .stroke(
                LinearGradient(
                    colors: [.clear, AppPalette.acid.opacity(0.20), AppPalette.primaryText.opacity(0.055), .clear],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                lineWidth: height
            )
            .frame(width: width, height: height)
    }

}
