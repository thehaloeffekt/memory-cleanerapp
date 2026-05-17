import SwiftUI

struct AmbientBackgroundView: View {
    var body: some View {
        ZStack {
            MeshGradient(
                width: 3,
                height: 3,
                points: basePoints,
                colors: [
                    Color(red: 0.10, green: 0.085, blue: 0.030),
                    AppPalette.void,
                    Color(red: 0.20, green: 0.15, blue: 0.035),
                    AppPalette.carbon,
                    Color(red: 0.045, green: 0.044, blue: 0.035),
                    Color(red: 0.24, green: 0.17, blue: 0.025),
                    AppPalette.void,
                    Color(red: 0.025, green: 0.024, blue: 0.020),
                    Color(red: 0.54, green: 0.36, blue: 0.005)
                ]
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [AppPalette.acid.opacity(0.24), .clear],
                center: .topTrailing,
                startRadius: 18,
                endRadius: 380
            )
            .ignoresSafeArea()
            .blendMode(.screen)

            RadialGradient(
                colors: [Color.white.opacity(0.08), .clear],
                center: .topLeading,
                startRadius: 10,
                endRadius: 320
            )
            .ignoresSafeArea()
            .blendMode(.softLight)

            RadialGradient(
                colors: [AppPalette.cyan.opacity(0.24), .clear],
                center: .bottomLeading,
                startRadius: 24,
                endRadius: 360
            )
            .ignoresSafeArea()
            .blendMode(.screen)

            LinearGradient(
                colors: [.black.opacity(0.06), .black.opacity(0.36), .black.opacity(0.82)],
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
                    colors: [.clear, AppPalette.acid.opacity(0.28), .white.opacity(0.10), .clear],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                lineWidth: height
            )
            .frame(width: width, height: height)
    }

    private var basePoints: [SIMD2<Float>] {
        [
            SIMD2<Float>(0.00, 0.00), SIMD2<Float>(0.50, 0.00), SIMD2<Float>(1.00, 0.00),
            SIMD2<Float>(0.00, 0.42), SIMD2<Float>(0.50, 0.50), SIMD2<Float>(1.00, 0.40),
            SIMD2<Float>(0.00, 1.00), SIMD2<Float>(0.48, 1.00), SIMD2<Float>(1.00, 1.00)
        ]
    }

}
