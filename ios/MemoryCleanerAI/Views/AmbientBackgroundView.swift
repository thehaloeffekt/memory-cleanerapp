import SwiftUI

struct AmbientBackgroundView: View {
    @State private var isShifted: Bool = false

    var body: some View {
        ZStack {
            MeshGradient(
                width: 3,
                height: 3,
                points: isShifted ? shiftedPoints : basePoints,
                colors: [
                    AppPalette.ink,
                    AppPalette.deepTeal,
                    Color(red: 0.00, green: 0.34, blue: 0.31),
                    Color(red: 0.03, green: 0.09, blue: 0.10),
                    AppPalette.emerald,
                    Color(red: 0.02, green: 0.20, blue: 0.28),
                    Color.black,
                    Color(red: 0.05, green: 0.27, blue: 0.24),
                    AppPalette.cyan.opacity(0.72)
                ]
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [AppPalette.acid.opacity(0.32), .clear],
                center: .topTrailing,
                startRadius: 24,
                endRadius: 360
            )
            .ignoresSafeArea()
            .blendMode(.screen)

            LinearGradient(
                colors: [.black.opacity(0.06), .black.opacity(0.42)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        }
        .task {
            withAnimation(.easeInOut(duration: 8).repeatForever(autoreverses: true)) {
                isShifted = true
            }
        }
    }

    private var basePoints: [SIMD2<Float>] {
        [
            SIMD2<Float>(0.00, 0.00), SIMD2<Float>(0.52, 0.00), SIMD2<Float>(1.00, 0.00),
            SIMD2<Float>(0.00, 0.48), SIMD2<Float>(0.52, 0.50), SIMD2<Float>(1.00, 0.42),
            SIMD2<Float>(0.00, 1.00), SIMD2<Float>(0.46, 1.00), SIMD2<Float>(1.00, 1.00)
        ]
    }

    private var shiftedPoints: [SIMD2<Float>] {
        [
            SIMD2<Float>(0.00, 0.00), SIMD2<Float>(0.42, 0.08), SIMD2<Float>(1.00, 0.00),
            SIMD2<Float>(0.08, 0.42), SIMD2<Float>(0.62, 0.44), SIMD2<Float>(0.92, 0.58),
            SIMD2<Float>(0.00, 1.00), SIMD2<Float>(0.58, 0.92), SIMD2<Float>(1.00, 1.00)
        ]
    }
}
