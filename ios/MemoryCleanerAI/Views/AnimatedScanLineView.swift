import SwiftUI

struct AnimatedScanLineView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scanOffset: CGFloat = -0.9
    let height: CGFloat

    var body: some View {
        GeometryReader { geometry in
            RoundedRectangle(cornerRadius: height / 2, style: .continuous)
                .fill(AppPalette.divider.opacity(0.42))
                .overlay(alignment: .leading) {
                    RoundedRectangle(cornerRadius: height / 2, style: .continuous)
                        .fill(AppPalette.actionGradient)
                        .frame(width: max(46, geometry.size.width * 0.30), height: height)
                        .shadow(color: AppPalette.acid.opacity(0.34), radius: 10)
                        .offset(x: scanOffset * geometry.size.width)
                }
                .clipShape(.rect(cornerRadius: height / 2, style: .continuous))
                .onAppear {
                    guard !reduceMotion else {
                        scanOffset = 0.16
                        return
                    }
                    scanOffset = -0.35
                    withAnimation(.easeInOut(duration: 1.15).repeatForever(autoreverses: true)) {
                        scanOffset = 0.72
                    }
                }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}
