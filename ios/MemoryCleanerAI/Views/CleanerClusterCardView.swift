import SwiftUI

struct CleanerClusterCardView: View {
    let cluster: CleanerCluster
    let isReviewed: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                iconStack

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 8) {
                        Text(cluster.title)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        if isReviewed {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundStyle(AppPalette.acid)
                        }
                    }

                    Text(cluster.subtitle)
                        .font(.caption)
                        .foregroundStyle(AppPalette.mutedText)
                        .lineLimit(2)

                    HStack(spacing: 8) {
                        Label("\(cluster.itemCount.compactCountFormatted)", systemImage: "photo.fill")
                        Text("•")
                        Text(cluster.reclaimableMB.storageFormatted)
                        Text("•")
                        Text(cluster.confidence.formatted(.percent.precision(.fractionLength(0))))
                    }
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(AppPalette.electricMint)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.black))
                    .foregroundStyle(.white.opacity(0.48))
            }
            .padding(14)
            .memoryCard(cornerRadius: 24)
            .opacity(isReviewed ? 0.56 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Review \(cluster.title), \(cluster.reclaimableMB.storageFormatted) reclaimable")
    }

    private var iconStack: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(kindColor.opacity(0.18))
                .frame(width: 58, height: 58)
            Image(systemName: iconName)
                .font(.title2.weight(.bold))
                .foregroundStyle(kindColor)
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
            Color.orange
        case .videos:
            Color.pink
        }
    }
}
