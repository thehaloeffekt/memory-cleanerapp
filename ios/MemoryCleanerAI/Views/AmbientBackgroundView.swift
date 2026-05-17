import SwiftUI

struct AmbientBackgroundView: View {
    @State private var isShifted: Bool = false
    @State private var orbitalGlow: Bool = false

    var body: some View {
        ZStack {
            MeshGradient(
                width: 3,
                height: 3,
                points: isShifted ? shiftedPoints : basePoints,
                colors: [
                    AppPalette.electricBlue,
                    AppPalette.royalBlue,
                    AppPalette.void,
                    Color(red: 0.02, green: 0.16, blue: 0.52),
                    AppPalette.midnight,
                    Color(red: 0.00, green: 0.42, blue: 0.76),
                    AppPalette.void,
                    Color(red: 0.015, green: 0.03, blue: 0.09),
                    AppPalette.cyan.opacity(0.78)
                ]
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [AppPalette.acid.opacity(orbitalGlow ? 0.30 : 0.18), .clear],
                center: .topTrailing,
                startRadius: 18,
                endRadius: orbitalGlow ? 330 : 460
            )
            .ignoresSafeArea()
            .blendMode(.screen)

            RadialGradient(
                colors: [AppPalette.cyan.opacity(0.42), .clear],
                center: .bottomLeading,
                startRadius: 22,
                endRadius: orbitalGlow ? 420 : 300
            )
            .ignoresSafeArea()
            .blendMode(.screen)

            LinearGradient(
                colors: [.black.opacity(0.05), .black.opacity(0.18), .black.opacity(0.58)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            GeometryReader { geometry in
                ZStack {
                    capsuleBand(width: geometry.size.width * 0.82, height: geometry.size.height * 0.18)
                        .rotationEffect(.degrees(-24))
                        .offset(x: -geometry.size.width * 0.30, y: -geometry.size.height * 0.20)
                    capsuleBand(width: geometry.size.width * 0.95, height: geometry.size.height * 0.16)
                        .rotationEffect(.degrees(16))
                        .offset(x: geometry.size.width * 0.24, y: geometry.size.height * 0.08)
                    capsuleBand(width: geometry.size.width * 0.72, height: geometry.size.height * 0.12)
                        .rotationEffect(.degrees(-18))
                        .offset(x: -geometry.size.width * 0.14, y: geometry.size.height * 0.36)
                }
                .opacity(0.22)
                .blur(radius: 1.5)
                .allowsHitTesting(false)
            }
        }
        .task {
            withAnimation(.easeInOut(duration: 8.5).repeatForever(autoreverses: true)) {
                isShifted = true
            }
            withAnimation(.easeInOut(duration: 3.8).repeatForever(autoreverses: true)) {
                orbitalGlow = true
            }
        }
    }

    private func capsuleBand(width: CGFloat, height: CGFloat) -> some View {
        Capsule()
            .stroke(
                LinearGradient(
                    colors: [.white.opacity(0.0), .white.opacity(0.28), AppPalette.electricBlue.opacity(0.08), .clear],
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

    private var shiftedPoints: [SIMD2<Float>] {
        [
            SIMD2<Float>(0.00, 0.00), SIMD2<Float>(0.38, 0.10), SIMD2<Float>(1.00, 0.00),
            SIMD2<Float>(0.09, 0.38), SIMD2<Float>(0.64, 0.43), SIMD2<Float>(0.92, 0.58),
            SIMD2<Float>(0.00, 1.00), SIMD2<Float>(0.60, 0.90), SIMD2<Float>(1.00, 1.00)
        ]
    }
}
