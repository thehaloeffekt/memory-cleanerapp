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
            HStack(alignment: .top, spacing: 16) {
                iconStack
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 12) {
                    headerStack

                    Text(cluster.subtitle)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)

                    statStack
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .layoutPriority(1)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.acid.opacity(0.84))
                    .frame(width: 36, height: 36)
                    .background(AppPalette.elevatedBase.opacity(0.68), in: .circle)
                    .overlay { Circle().stroke(AppPalette.border.opacity(0.58), lineWidth: 1) }
                    .shadow(color: AppPalette.acid.opacity(0.14), radius: 10, y: 5)
                    .padding(.top, 4)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .memoryCard(cornerRadius: 28)
            .overlay(alignment: .bottomLeading) {
                Capsule()
                    .fill(kindColor)
                    .frame(width: isReviewed ? 46 : 88, height: 3)
                    .padding(.leading, 28)
                    .shadow(color: kindColor.opacity(0.52), radius: 11)
            }
            .opacity(isReviewed ? 0.62 : 1)
        }
        .buttonStyle(PremiumPressButtonStyle())
        .accessibilityLabel(accessibilitySummary)
    }

    private var headerStack: some View {
        HStack(alignment: .center, spacing: 9) {
            titlePill

            if isReviewed {
                Image(systemName: "checkmark.seal.fill")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                    .symbolEffect(.pulse, value: isReviewed)
                    .accessibilityLabel("Reviewed")
            }
        }
    }

    private var titlePill: some View {
        Text(reviewTitle)
            .font(.system(.subheadline, weight: .black).width(.condensed))
            .foregroundStyle(AppPalette.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.84)
            .padding(.horizontal, 13)
            .padding(.vertical, 7)
            .background(AppPalette.actionGradient, in: .capsule)
            .overlay {
                Capsule()
                    .stroke(Color.white.opacity(0.16), lineWidth: 1)
            }
            .shadow(color: AppPalette.acid.opacity(0.26), radius: 12, y: 6)
            .accessibilityLabel(reviewTitle)
    }

    private var statStack: some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(metricLines, id: \.label) { metric in
                metricLine(metric)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppPalette.secondaryBackground.opacity(0.58), in: .rect(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(AppPalette.border.opacity(0.62), lineWidth: 1)
        }
    }

    private func metricLine(_ metric: CardMetric) -> some View {
        (Text("\(metric.label): ")
            .font(.caption2.weight(.black))
            .foregroundStyle(AppPalette.mutedText)
        + Text(metric.value)
            .font(.caption.weight(.black))
            .foregroundStyle(AppPalette.primaryText)
        + Text(metric.detail.map { " \($0)" } ?? "")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(AppPalette.mutedText))
        .lineLimit(3)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityLabel("\(metric.label): \(metric.value)\(metric.detail.map { " \($0)" } ?? "")")
    }

    private var iconStack: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 21, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [kindColor.opacity(0.24), AppPalette.elevatedBase.opacity(0.76), AppPalette.background.opacity(0.80)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 21, style: .continuous)
                        .stroke(kindColor.opacity(0.36), lineWidth: 1)
                }
                .shadow(color: kindColor.opacity(0.24), radius: 18, y: 10)
                .frame(width: 62, height: 62)
            Image(systemName: iconName)
                .font(.title2.weight(.black))
                .foregroundStyle(kindColor)
                .shadow(color: kindColor.opacity(0.50), radius: 8)
        }
    }

    private var metricLines: [CardMetric] {
        switch cluster.kind {
        case .duplicates:
            [
                CardMetric(label: "Exact duplicate photos found", value: cluster.itemCount.compactCountFormatted, detail: nil),
                CardMetric(label: "Storage to free", value: cluster.reclaimableMB.storageFormatted, detail: nil),
                CardMetric(label: "Cleanup confidence", value: percentText, detail: "of these are safe duplicate recommendations")
            ]
        case .similar:
            [
                CardMetric(label: "Similar photos found", value: cluster.itemCount.compactCountFormatted, detail: nil),
                CardMetric(label: "Storage to free", value: cluster.reclaimableMB.storageFormatted, detail: nil),
                CardMetric(label: "Review confidence", value: percentText, detail: "likely extra similar photos to review")
            ]
        case .selfies, .livePhotos, .bursts, .animated, .rawPhotos:
            [
                CardMetric(label: "Items ready to review", value: cluster.itemCount.compactCountFormatted, detail: nil),
                CardMetric(label: "Potential space", value: cluster.reclaimableMB.storageFormatted, detail: nil),
                CardMetric(label: "Selection mode", value: "Manual", detail: "nothing is selected automatically")
            ]
        case .screenshots:
            [
                CardMetric(label: "Screenshots found", value: cluster.itemCount.compactCountFormatted, detail: nil),
                CardMetric(label: "Storage to free", value: cluster.reclaimableMB.storageFormatted, detail: nil),
                CardMetric(label: "Cleanup confidence", value: percentText, detail: "likely screenshots you may not need anymore")
            ]
        case .blurry:
            [
                CardMetric(label: "Blurry photos found", value: cluster.itemCount.compactCountFormatted, detail: nil),
                CardMetric(label: "Storage to free", value: cluster.reclaimableMB.storageFormatted, detail: nil),
                CardMetric(label: "Review confidence", value: percentText, detail: "likely blurry photos with low quality")
            ]
        case .videos, .screenRecordings, .proResVideos, .allVideos:
            [
                CardMetric(label: cluster.kind == .videos ? "Large videos found" : "Videos ready to review", value: videoCountText, detail: nil),
                CardMetric(label: "Estimated savings", value: videoSavingsText, detail: nil),
                CardMetric(label: "Compression savings", value: videoReductionText, detail: "estimated size reduction after compression")
            ]
        case .compressedVideos:
            [
                CardMetric(label: "Compressed videos", value: videoCountText, detail: nil),
                CardMetric(label: "Storage saved", value: videoSavingsText, detail: nil),
                CardMetric(label: "Original status", value: "Review", detail: "compare compressed copies and originals")
            ]
        case .contacts:
            [
                CardMetric(label: "Duplicate groups found", value: contactGroupText, detail: nil),
                CardMetric(label: "Contacts to review", value: contactReviewText, detail: nil),
                CardMetric(label: "Merge confidence", value: percentText, detail: "likely duplicate contacts ready for merge review")
            ]
        }
    }

    private var percentText: String {
        cluster.confidence.formatted(.percent.precision(.fractionLength(0)))
    }

    private var videoCountText: String {
        let count = cluster.videoSummary.largeVideosFound > 0 ? cluster.videoSummary.largeVideosFound : cluster.itemCount
        return count.compactCountFormatted
    }

    private var videoSavingsText: String {
        let savings = cluster.videoSummary.estimatedSavingsMB > 0 ? cluster.videoSummary.estimatedSavingsMB : cluster.reclaimableMB
        return savings.storageFormatted
    }

    private var videoReductionText: String {
        let reduction = cluster.videoSummary.estimatedReductionPercent > 0 ? cluster.videoSummary.estimatedReductionPercent : cluster.confidence
        return reduction.formatted(.percent.precision(.fractionLength(0)))
    }

    private var contactGroupText: String {
        let count = cluster.contactsSummary.duplicateGroupCount > 0 ? cluster.contactsSummary.duplicateGroupCount : cluster.contactGroups.count
        return count.compactCountFormatted
    }

    private var contactReviewText: String {
        let count = cluster.contactsSummary.contactsReviewed > 0 ? cluster.contactsSummary.contactsReviewed : cluster.itemCount
        return count.compactCountFormatted
    }

    private var accessibilitySummary: String {
        metricLines.reduce("Review \(reviewTitle)") { partial, metric in
            var line = ", \(metric.label) \(metric.value)"
            if let detail = metric.detail {
                line += " \(detail)"
            }
            return partial + line
        }
    }

    private var reviewTitle: String {
        switch cluster.kind {
        case .duplicates:
            "Exact Duplicates"
        case .similar:
            "Similar Shots"
        case .selfies:
            "Selfies"
        case .livePhotos:
            "Live Photos"
        case .screenRecordings:
            "Screen Recordings"
        case .bursts:
            "Bursts"
        case .screenshots:
            "Screenshot Pileup"
        case .animated:
            "Animated"
        case .rawPhotos:
            "RAW Photos"
        case .blurry:
            "Blurry Photos"
        case .videos:
            "Large Videos"
        case .proResVideos:
            "ProRes Videos"
        case .allVideos:
            "All Videos"
        case .compressedVideos:
            "Compressed by App"
        case .contacts:
            "Duplicate Contacts"
        }
    }

    private var iconName: String {
        switch cluster.kind {
        case .duplicates:
            "doc.on.doc.fill"
        case .similar:
            "square.stack.3d.up.fill"
        case .selfies:
            "person.crop.square.fill"
        case .livePhotos:
            "livephoto"
        case .screenRecordings:
            "record.circle.fill"
        case .bursts:
            "square.stack.3d.up.fill"
        case .screenshots:
            "iphone.gen3"
        case .animated:
            "sparkles.rectangle.stack.fill"
        case .rawPhotos:
            "camera.aperture"
        case .blurry:
            "camera.filters"
        case .videos:
            "play.rectangle.fill"
        case .proResVideos:
            "film.stack.fill"
        case .allVideos:
            "video.fill"
        case .compressedVideos:
            "arrow.down.forward.video.fill"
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
        case .selfies, .livePhotos, .bursts, .animated, .rawPhotos:
            AppPalette.acid.opacity(0.82)
        case .screenshots:
            AppPalette.acid.opacity(0.74)
        case .blurry:
            AppPalette.acid.opacity(0.88)
        case .videos, .screenRecordings, .proResVideos, .allVideos:
            AppPalette.amberShadow
        case .compressedVideos:
            AppPalette.acid
        case .contacts:
            AppPalette.acid
        }
    }
}

nonisolated private struct CardMetric: Hashable {
    let label: String
    let value: String
    let detail: String?
}
