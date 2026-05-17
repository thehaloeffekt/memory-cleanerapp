import SwiftUI

struct PhotoGridLoadingView: View {
    let tileCount: Int

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 102), spacing: 12)], spacing: 12) {
            ForEach(0..<tileCount, id: \.self) { index in
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                AppPalette.acid.opacity(index == 0 ? 0.18 : 0.08),
                                .white.opacity(0.055),
                                .black.opacity(0.22)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .aspectRatio(0.78, contentMode: .fit)
                    .overlay(alignment: .topTrailing) {
                        Circle()
                            .fill(index.isMultiple(of: 2) ? AppPalette.acid.opacity(0.20) : .white.opacity(0.12))
                            .frame(width: 20, height: 20)
                            .padding(10)
                    }
                    .overlay {
                        Image(systemName: index.isMultiple(of: 3) ? "photo.fill" : "sparkles")
                            .font(.title3.weight(.black))
                            .foregroundStyle(.white.opacity(0.26))
                    }
            }
        }
        .loadingShimmer()
        .accessibilityLabel("Loading photo thumbnails")
    }
}
