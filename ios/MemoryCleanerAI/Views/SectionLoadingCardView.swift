import SwiftUI

struct SectionLoadingCardView: View {
    let title: String
    let rowCount: Int
    let showsHeader: Bool
    let showsMetricPills: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if showsHeader {
                VStack(alignment: .leading, spacing: 8) {
                    Text(title)
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppPalette.electricMint)
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(.white.opacity(0.20))
                        .frame(width: 190, height: 14)
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(.white.opacity(0.12))
                        .frame(width: 250, height: 10)
                }
            }

            if showsMetricPills {
                HStack(spacing: 10) {
                    ForEach(0..<3, id: \.self) { index in
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(.white.opacity(index == 1 ? 0.16 : 0.10))
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                    }
                }
            }

            ForEach(0..<rowCount, id: \.self) { index in
                HStack(spacing: 14) {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(AppPalette.electricMint.opacity(index == 0 ? 0.20 : 0.12))
                        .frame(width: 58, height: 58)

                    VStack(alignment: .leading, spacing: 8) {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(.white.opacity(0.18))
                            .frame(height: 13)
                            .frame(maxWidth: index == 1 ? 160 : 210)
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(.white.opacity(0.10))
                            .frame(height: 10)
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(AppPalette.electricMint.opacity(0.16))
                            .frame(width: 120, height: 9)
                    }
                }
                .padding(14)
                .background(.white.opacity(0.06), in: .rect(cornerRadius: 24, style: .continuous))
            }
        }
        .padding(18)
        .memoryCard(cornerRadius: 28)
        .loadingShimmer()
        .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
        .accessibilityLabel(title)
        .accessibilityValue("Loading")
    }
}
