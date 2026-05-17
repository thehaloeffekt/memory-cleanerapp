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
                        colors: [AppPalette.electricBlue.opacity(0.16), .clear],
                        center: .center,
                        startRadius: 12,
                        endRadius: size * 0.46
                    )
                )

            Circle()
                .stroke(.white.opacity(0.09), lineWidth: lineWidth)
                .overlay {
                    Circle()
                        .stroke(.white.opacity(0.05), style: StrokeStyle(lineWidth: 1, dash: [2, 8]))
                        .padding(lineWidth * 1.35)
                }

            Circle()
                .trim(from: 0, to: max(0.03, min(1, progress)))
                .stroke(
                    AngularGradient(
                        colors: [tint, AppPalette.cyan, AppPalette.acid, tint],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: tint.opacity(0.46), radius: 22)
                .shadow(color: AppPalette.acid.opacity(0.18), radius: 12)
                .animation(.spring(response: 0.7, dampingFraction: 0.82), value: progress)
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Storage progress")
        .accessibilityValue(progress.formatted(.percent.precision(.fractionLength(0))))
    }
}
