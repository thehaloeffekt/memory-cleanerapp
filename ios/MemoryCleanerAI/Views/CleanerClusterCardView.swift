import SwiftUI

struct CleanerClusterCardView: View, Equatable {
    let cluster: CleanerCluster
    let isReviewed: Bool
    let action: () -> Void

    static func == (lhs: CleanerClusterCardView, rhs: CleanerClusterCardView) -> Bool {
        lhs.cluster == rhs.cluster && lhs.isReviewed == rhs.isReviewed
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                iconStack

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(cluster.title)
                            .font(.system(.headline, weight: .black).width(.condensed))
                            .foregroundStyle(AppPalette.primaryText)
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
                        Label("\(cluster.itemCount.compactCountFormatted)", systemImage: cluster.kind == .contacts ? "person.crop.circle.fill" : "photo.fill")
                        Text("•")
                        Text(cluster.kind == .contacts ? "\(cluster.contactsSummary.cleanupActionCount.compactCountFormatted) actions" : cluster.reclaimableMB.storageFormatted)
                        Text("•")
                        Text(cluster.confidence.formatted(.percent.precision(.fractionLength(0))))
                    }
                    .font(.caption2.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.acid.opacity(0.80))
                    .frame(width: 32, height: 32)
                    .background(AppPalette.elevatedBase.opacity(0.62), in: .circle)
                    .overlay { Circle().stroke(AppPalette.border.opacity(0.50), lineWidth: 1) }
            }
            .padding(14)
            .memoryCard(cornerRadius: 26)
            .overlay(alignment: .bottomLeading) {
                Capsule()
                    .fill(kindColor)
                    .frame(width: isReviewed ? 46 : 88, height: 3)
                    .padding(.leading, 24)
                    .shadow(color: kindColor.opacity(0.52), radius: 11)
            }
            .opacity(isReviewed ? 0.62 : 1)
        }
        .buttonStyle(PremiumPressButtonStyle())
        .accessibilityLabel("Review \(cluster.title), \(cluster.reclaimableMB.storageFormatted) reclaimable")
    }

    private var iconStack: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [kindColor.opacity(0.24), AppPalette.elevatedBase.opacity(0.76), AppPalette.background.opacity(0.80)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(kindColor.opacity(0.36), lineWidth: 1)
                }
                .shadow(color: kindColor.opacity(0.24), radius: 18, y: 10)
                .frame(width: 60, height: 60)
            Image(systemName: iconName)
                .font(.title2.weight(.black))
                .foregroundStyle(kindColor)
                .shadow(color: kindColor.opacity(0.50), radius: 8)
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
        case .contacts:
            "person.2.fill"
        }
    }

    private var kindColor: Color {
        switch cluster.kind {
        case .duplicates:
            AppPalette.acid
        case .similar:
            AppPalette.yellowGlow
        case .screenshots:
            AppPalette.acid.opacity(0.74)
        case .blurry:
            AppPalette.acid.opacity(0.88)
        case .videos:
            AppPalette.amberShadow
        case .contacts:
            AppPalette.acid
        }
    }
}
