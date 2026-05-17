import SwiftUI

struct CleanerClusterCardView: View {
    let cluster: CleanerCluster
    let isReviewed: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                iconStack

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(cluster.title)
                            .font(.system(.headline, weight: .black).width(.condensed))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        if isReviewed {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundStyle(AppPalette.acid)
                                .symbolEffect(.pulse, value: isReviewed)
                        }
                    }

                    Text(cluster.subtitle)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineLimit(2)

                    HStack(spacing: 8) {
                        Label("\(cluster.itemCount.compactCountFormatted)", systemImage: "photo.fill")
                        Text("•")
                        Text(cluster.reclaimableMB.storageFormatted)
                        Text("•")
                        Text(cluster.confidence.formatted(.percent.precision(.fractionLength(0))))
                    }
                    .font(.caption2.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.black))
                    .foregroundStyle(.white.opacity(0.58))
                    .frame(width: 32, height: 32)
                    .background(.white.opacity(0.07), in: .circle)
            }
            .padding(14)
            .memoryCard(cornerRadius: 26)
            .overlay(alignment: .bottomLeading) {
                Capsule()
                    .fill(kindColor)
                    .frame(width: isReviewed ? 46 : 88, height: 3)
                    .padding(.leading, 24)
                    .shadow(color: kindColor.opacity(0.45), radius: 10)
            }
            .opacity(isReviewed ? 0.62 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Review \(cluster.title), \(cluster.reclaimableMB.storageFormatted) reclaimable")
    }

    private var iconStack: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [kindColor.opacity(0.34), .white.opacity(0.08), .black.opacity(0.10)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(.white.opacity(0.16), lineWidth: 1)
                }
                .shadow(color: kindColor.opacity(0.22), radius: 18, y: 10)
                .frame(width: 60, height: 60)
            Image(systemName: iconName)
                .font(.title2.weight(.black))
                .foregroundStyle(.white)
        }
    }

    private var iconName: String {
        switch cluster.kind {
        case .duplicates:
            "doc.on.doc.fill"
        case .similar:
            "square.stack.3d.up.fill"
        case .screenshots:
            "iphone.gen3"
        case .blurry:
            "camera.filters"
        case .videos:
            "play.rectangle.fill"
        }
    }

    private var kindColor: Color {
        switch cluster.kind {
        case .duplicates:
            AppPalette.electricMint
        case .similar:
            AppPalette.cyan
        case .screenshots:
            AppPalette.acid
        case .blurry:
            AppPalette.warning
        case .videos:
            Color(red: 1.0, green: 0.22, blue: 0.56)
        }
    }
}
