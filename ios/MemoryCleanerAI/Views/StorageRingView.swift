import SwiftUI

struct StorageRingView: View {
    let progress: Double
    let lineWidth: CGFloat
    let size: CGFloat
    let tint: Color

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [AppPalette.acid.opacity(0.18), .black.opacity(0.20), .clear],
                        center: .center,
                        startRadius: 4,
                        endRadius: size * 0.52
                    )
                )

            Circle()
                .stroke(.white.opacity(0.08), lineWidth: lineWidth)
                .overlay {
                    Circle()
                        .stroke(AppPalette.acid.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [3, 8]))
                        .padding(lineWidth * 1.35)
                }

            Circle()
                .trim(from: 0, to: max(0.03, min(1, progress)))
                .stroke(
                    AngularGradient(
                        colors: [AppPalette.acid, .white, AppPalette.cyan, AppPalette.acid],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: AppPalette.acid.opacity(0.58), radius: 20)
                .shadow(color: .white.opacity(0.16), radius: 8)
                .animation(.spring(response: 0.56, dampingFraction: 0.86), value: progress)
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Storage progress")
        .accessibilityValue(progress.formatted(.percent.precision(.fractionLength(0))))
    }
}
