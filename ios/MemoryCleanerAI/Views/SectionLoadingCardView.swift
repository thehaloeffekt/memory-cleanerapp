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
                    Label(title, systemImage: "sparkle.magnifyingglass")
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppPalette.acid)
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(AppPalette.mutedIcon.opacity(0.34))
                        .frame(width: 190, height: 14)
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(AppPalette.acid.opacity(0.13))
                        .frame(width: 250, height: 10)
                }
            }

            if showsMetricPills {
                HStack(spacing: 10) {
                    ForEach(0..<3, id: \.self) { index in
                        RoundedRectangle(cornerRadius: 19, style: .continuous)
                            .fill(index == 1 ? AppPalette.acid.opacity(0.16) : AppPalette.elevatedBase.opacity(0.62))
                            .overlay {
                                RoundedRectangle(cornerRadius: 19, style: .continuous)
                                    .stroke(index == 1 ? AppPalette.brightStroke : AppPalette.border.opacity(0.50), lineWidth: 1)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                    }
                }
            }

            AnimatedScanLineView(height: 7)

            ForEach(0..<rowCount, id: \.self) { index in
                HStack(spacing: 14) {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(index == 0 ? AppPalette.actionGradient : LinearGradient(colors: [AppPalette.acid.opacity(0.14), AppPalette.elevatedBase.opacity(0.62)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 58, height: 58)
                        .shadow(color: AppPalette.acid.opacity(index == 0 ? 0.22 : 0.08), radius: 14, y: 7)

                    VStack(alignment: .leading, spacing: 8) {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(AppPalette.mutedIcon.opacity(0.34))
                            .frame(height: 13)
                            .frame(maxWidth: index == 1 ? 160 : 210)
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(AppPalette.divider.opacity(0.46))
                            .frame(height: 10)
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(AppPalette.acid.opacity(0.18))
                            .frame(width: 120, height: 9)
                    }
                }
                .padding(14)
                .background(AppPalette.elevatedBase.opacity(0.52), in: .rect(cornerRadius: 24, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(AppPalette.border.opacity(0.48), lineWidth: 1)
                }
            }
        }
        .padding(18)
        .memoryCard(cornerRadius: 30)
        .loadingShimmer()
        .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
        .accessibilityLabel(title)
        .accessibilityValue("Loading")
    }
}
