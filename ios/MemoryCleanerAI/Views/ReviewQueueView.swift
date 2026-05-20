import SwiftUI
import Photos
import UIKit

struct ReviewQueueView: View {
    let viewModel: CleanerViewModel

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                heroCard

                if viewModel.isScanning {
                    SectionLoadingCardView(title: "Preparing visual review queue", rowCount: 5, showsHeader: true, showsMetricPills: true)
                } else if !viewModel.hasCompletedScanResults {
                    emptyReviewQueueCard
                        .contentReveal(delay: 0.02)
                    safetyEducationSection
                        .contentReveal(delay: 0.08)
                } else {
                    bestNextReviewCard
                        .contentReveal(delay: 0.02)

                    LazyVStack(spacing: 14) {
                        ForEach(Array(categoryClusters.enumerated()), id: \.element.id) { index, cluster in
                            ReviewCategoryCard(
                                cluster: cluster,
                                isReviewed: viewModel.reviewedClusterIDs.contains(cluster.id),
                                isFeatured: false
                            ) {
                                viewModel.openReview(cluster)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentReveal(delay: min(0.16, Double(index) * 0.026))
                            .transition(.opacity.combined(with: .move(edge: .bottom)))

                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    skippedItemsNotice
                        .contentReveal(delay: 0.10)

                    safetyEducationSection
                        .contentReveal(delay: 0.12)

                    if viewModel.reviewedCount > 0 {
                        Button {
                            withAnimation(.snappy) {
                                viewModel.restoreDemo()
                            }
                        } label: {
                            Label("Restore demo queue", systemImage: "arrow.counterclockwise")
                                .font(.headline.weight(.black))
                                .frame(maxWidth: .infinity)
                                .frame(height: 54)
                                .foregroundStyle(AppPalette.acid)
                                .premiumGlassControl(cornerRadius: 27)
                        }
                        .buttonStyle(PremiumPressButtonStyle())
                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    }
                }
            }
            .padding(.horizontal, horizontalPadding)
            .padding(.top, 10)
            .padding(.bottom, 118)
        }
        .scrollIndicators(.hidden)
        .animation(.snappy(duration: 0.28), value: viewModel.phase)
        .animation(.snappy(duration: 0.28), value: viewModel.reviewedCount)
    }

    private var horizontalPadding: CGFloat {
        UIDevice.current.userInterfaceIdiom == .pad ? 28 : 20
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 9) {
                    Text("Review Queue")
                        .font(.system(size: 42, weight: .black, design: .rounded).width(.compressed))
                        .foregroundStyle(AppPalette.primaryText)
                        .minimumScaleFactor(0.82)

                    Text(viewModel.hasCompletedScanResults ? "Swipe-free, deliberate cleanup. Every group is separated clearly so you can manually choose what to review." : "No full scan runs at startup. Start from Clean when you want recommendations prepared.")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(spacing: 5) {
                    Text("\(viewModel.reviewedCount)/\(max(viewModel.reviewClusters.count, 1))")
                        .font(.system(size: 20, weight: .black, design: .rounded).width(.condensed))
                        .foregroundStyle(AppPalette.ink)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(AppPalette.actionGradient, in: .capsule)
                        .shadow(color: AppPalette.acid.opacity(0.32), radius: 16, y: 9)

                    Text("Categories\nReviewed")
                        .font(.system(size: 9, weight: .black, design: .rounded))
                        .foregroundStyle(AppPalette.secondaryText)
                        .multilineTextAlignment(.center)
                        .lineSpacing(1)
                }
                .accessibilityElement(children: .combine)
            }

            ProgressView(value: Double(viewModel.reviewedCount), total: Double(max(viewModel.reviewClusters.count, 1)))
                .tint(AppPalette.acid)
                .scaleEffect(x: 1, y: 1.22, anchor: .center)
                .shadow(color: AppPalette.acid.opacity(0.28), radius: 10)
        }
        .padding(20)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(AppPalette.acid.opacity(0.23))
                .frame(width: 170, height: 170)
                .blur(radius: 36)
                .offset(x: 66, y: -70)
        }
        .background(alignment: .bottomLeading) {
            Circle()
                .fill(AppPalette.yellowGlow.opacity(0.12))
                .frame(width: 150, height: 150)
                .blur(radius: 34)
                .offset(x: -78, y: 44)
        }
        .memoryCard(cornerRadius: 34)
    }

    private var emptyReviewQueueCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Manual Scan Required", systemImage: "sparkles.rectangle.stack.fill")
                .font(.caption.weight(.black))
                .textCase(.uppercase)
                .kerning(0.9)
                .foregroundStyle(AppPalette.acid)

            VStack(alignment: .leading, spacing: 8) {
                Text("Review queue is waiting")
                    .font(.title3.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Text("Start a scan from the Clean tab when you want Memory Cleaner AI to prepare photo, video, screenshot, and contact recommendations.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineSpacing(2)
            }

            Button {
                withAnimation(.snappy) {
                    viewModel.selectTab(.clean)
                }
            } label: {
                Label("Go to Clean", systemImage: "arrow.left.circle.fill")
                    .font(.headline.weight(.black))
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .foregroundStyle(AppPalette.ink)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 26, style: .continuous))
            }
            .buttonStyle(PremiumPressButtonStyle())
        }
        .padding(18)
        .memoryCard(cornerRadius: 28)
    }

    @ViewBuilder
    private var bestNextReviewCard: some View {
        if let cluster = bestNextCluster {
            VStack(alignment: .leading, spacing: 11) {
                Label("Best Next Review", systemImage: "sparkles.rectangle.stack.fill")
                    .font(.caption.weight(.black))
                    .textCase(.uppercase)
                    .kerning(0.9)
                    .foregroundStyle(AppPalette.acid)

                ReviewCategoryCard(cluster: cluster, isReviewed: false, isFeatured: true) {
                    viewModel.openReview(cluster)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 12) {
                Label("Best Next Review", systemImage: "checkmark.seal.fill")
                    .font(.caption.weight(.black))
                    .textCase(.uppercase)
                    .kerning(0.9)
                    .foregroundStyle(AppPalette.acid)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Your review queue looks clean")
                        .font(.title3.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                    Text("No urgent cleanup categories need attention right now. Scan again anytime to refresh recommendations.")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineSpacing(2)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .memoryCard(cornerRadius: 28)
            }
        }
    }

    private var categoryClusters: [CleanerCluster] {
        let featuredID = bestNextCluster?.id
        return viewModel.reviewClusters.filter { cluster in
            guard let featuredID else { return true }
            return cluster.id != featuredID
        }
    }

    private var bestNextCluster: CleanerCluster? {
        viewModel.reviewClusters
            .filter { !viewModel.reviewedClusterIDs.contains($0.id) }
            .filter { $0.itemCount > 0 || $0.reclaimableMB > 0 || !$0.contactGroups.isEmpty || !$0.videoGroups.isEmpty || !$0.photoGroups.isEmpty }
            .sorted { lhs, rhs in
                let lhsScore = priorityScore(for: lhs)
                let rhsScore = priorityScore(for: rhs)
                if lhsScore == rhsScore { return lhs.confidence > rhs.confidence }
                return lhsScore > rhsScore
            }
            .first
    }

    private func priorityScore(for cluster: CleanerCluster) -> Double {
        let storageWeight = Double(cluster.reclaimableMB) * 4.0
        let confidenceWeight = cluster.confidence * 900.0
        let itemWeight = Double(cluster.itemCount) * (cluster.kind == .contacts ? 1.6 : 0.55)
        let safetyBoost: Double = cluster.kind == .duplicates ? 850.0 : 0.0
        let videoBoost: Double = (cluster.kind == .videos || cluster.kind == .compressedVideos) && cluster.reclaimableMB > 1000 ? 700.0 : 0.0
        return storageWeight + confidenceWeight + itemWeight + safetyBoost + videoBoost
    }

    @ViewBuilder
    private var skippedItemsNotice: some View {
        if viewModel.reviewSkipSummary.hasSkippedItems {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "exclamationmark.magnifyingglass")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.ink)
                    .frame(width: 42, height: 42)
                    .background(AppPalette.actionGradient, in: .circle)
                    .shadow(color: AppPalette.acid.opacity(0.20), radius: 12, y: 7)

                VStack(alignment: .leading, spacing: 5) {
                    Text("Some items were skipped")
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                    Text("\(viewModel.reviewSkipSummary.summaryText) could not be loaded or are no longer available, so they were not added to the Review Queue.")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineSpacing(2)
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .memoryCard(cornerRadius: 26)
        }
    }

    private var safetyEducationSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("How It Works — Easy & Safe")
                .font(.title3.weight(.black))
                .foregroundStyle(AppPalette.primaryText)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 144), spacing: 10)], spacing: 10) {
                ReviewSafetyInfoCard(icon: "eye.fill", title: "See Before You Clean", message: "Open a category, inspect details, then manually choose items.")
                ReviewSafetyInfoCard(icon: "hand.tap.fill", title: "Manual Selection", message: "Large videos and media groups wait for your tap before cleanup.")
                ReviewSafetyInfoCard(icon: "checkmark.shield.fill", title: "100% Safe", message: "Nothing is deleted automatically. You review and confirm everything.")
                ReviewSafetyInfoCard(icon: "sparkles", title: "Best First", message: "The highest-impact category is surfaced first, but you stay in control.")
                ReviewSafetyInfoCard(icon: "arrow.clockwise.circle.fill", title: "Always Up to Date", message: "Scan anytime to refresh results as new photos and videos are added.")
                ReviewSafetyInfoCard(icon: "lock.shield.fill", title: "Privacy First", message: "Your data stays on your device. We don’t see or store personal content.")
            }
        }
        .padding(18)
        .memoryCard(cornerRadius: 30)
    }
}

private struct ReviewCategoryCard: View {
    let cluster: CleanerCluster
    let isReviewed: Bool
    let isFeatured: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: isFeatured ? 15 : 13) {
                HStack(alignment: .top, spacing: 13) {
                    iconView

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .center, spacing: 8) {
                            titlePill

                            if isReviewed {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.caption.weight(.black))
                                    .foregroundStyle(AppPalette.acid)
                                    .accessibilityLabel("Reviewed")
                            }
                        }

                        Text(explanation)
                            .font((isFeatured ? Font.subheadline : Font.caption).weight(.semibold))
                            .foregroundStyle(AppPalette.mutedText)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    arrowButton
                }

                controlCueStrip
                previewStrip

                LazyVGrid(columns: [GridItem(.adaptive(minimum: isFeatured ? 94 : 82), spacing: 8)], spacing: 8) {
                    ForEach(metricChips, id: \.self) { chip in
                        MetricChipView(text: chip, isHighlighted: chip == metricChips.last && isEmphasisChip(chip))
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: cardMinimumHeight, alignment: .topLeading)
            .background(alignment: .topTrailing) {
                Circle()
                    .fill(AppPalette.acid.opacity(isFeatured ? 0.22 : 0.13))
                    .frame(width: isFeatured ? 150 : 112, height: isFeatured ? 150 : 112)
                    .blur(radius: isFeatured ? 34 : 28)
                    .offset(x: 50, y: -58)
            }
            .memoryCard(cornerRadius: isFeatured ? 32 : 28)
            .overlay(alignment: .bottomLeading) {
                Capsule()
                    .fill(AppPalette.actionGradient)
                    .frame(width: isFeatured ? 118 : (isReviewed ? 48 : 86), height: 3)
                    .padding(.leading, 24)
                    .shadow(color: AppPalette.acid.opacity(0.44), radius: 10)
            }
            .opacity(isReviewed ? 0.66 : 1)
        }
        .buttonStyle(PremiumPressButtonStyle())
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityLabel("Open \(title) review")
    }

    private var cardMinimumHeight: CGFloat {
        isFeatured ? 248 : 248
    }

    private var iconView: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [AppPalette.acid.opacity(0.24), AppPalette.elevatedBase.opacity(0.82), AppPalette.background.opacity(0.90)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(AppPalette.acid.opacity(0.34), lineWidth: 1)
                }
                .shadow(color: AppPalette.acid.opacity(0.20), radius: 16, y: 8)

            Image(systemName: iconName)
                .font((isFeatured ? Font.title2 : Font.headline).weight(.black))
                .foregroundStyle(AppPalette.acid)
                .shadow(color: AppPalette.acid.opacity(0.44), radius: 7)
        }
        .frame(width: isFeatured ? 58 : 52, height: isFeatured ? 58 : 52)
    }

    private var titlePill: some View {
        Text(title)
            .font(.system(isFeatured ? .headline : .subheadline, weight: .black).width(.condensed))
            .foregroundStyle(AppPalette.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.78)
            .padding(.horizontal, 13)
            .padding(.vertical, 7)
            .background(AppPalette.actionGradient, in: .capsule)
            .overlay { Capsule().stroke(Color.white.opacity(0.17), lineWidth: 1) }
            .shadow(color: AppPalette.acid.opacity(0.25), radius: 12, y: 6)
    }

    private var arrowButton: some View {
        Image(systemName: "arrow.up.right")
            .font(.caption.weight(.black))
            .foregroundStyle(AppPalette.acid)
            .frame(width: 38, height: 38)
            .background(AppPalette.elevatedBase.opacity(0.78), in: .circle)
            .overlay { Circle().stroke(AppPalette.border.opacity(0.62), lineWidth: 1) }
            .shadow(color: AppPalette.acid.opacity(0.15), radius: 10, y: 5)
            .accessibilityHidden(true)
    }

    private var controlCueStrip: some View {
        HStack(spacing: 8) {
            cuePill(text: manualCueText, icon: "hand.tap.fill", isHighlighted: true)
            cuePill(text: safetyCueText, icon: "shield.checkered", isHighlighted: false)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private func cuePill(text: String, icon: String, isHighlighted: Bool) -> some View {
        Label(text, systemImage: icon)
            .font(.system(size: 10, weight: .black, design: .rounded))
            .lineLimit(1)
            .minimumScaleFactor(0.74)
            .foregroundStyle(isHighlighted ? AppPalette.ink : AppPalette.acid)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(isHighlighted ? AnyShapeStyle(AppPalette.actionGradient) : AnyShapeStyle(AppPalette.elevatedBase.opacity(0.72)), in: .capsule)
            .overlay {
                Capsule()
                    .stroke(isHighlighted ? AppPalette.primaryText.opacity(0.18) : AppPalette.acid.opacity(0.26), lineWidth: 1)
            }
            .shadow(color: (isHighlighted ? AppPalette.acid : AppPalette.void).opacity(0.16), radius: 8, y: 4)
    }

    private var previewStrip: some View {
        HStack(spacing: isFeatured ? 9 : 8) {
            switch cluster.kind {
            case .contacts:
                ForEach(contactPreviewItems.prefix(previewLimit), id: \.id) { contact in
                    ContactAvatarPreview(contact: contact, size: previewTileSize, showsName: isFeatured)
                }
                if contactExtraCount > 0 {
                    MorePreviewTile(count: contactExtraCount, size: previewTileSize)
                }
                if contactPreviewItems.isEmpty {
                    ForEach(0..<min(previewLimit, 4), id: \.self) { index in
                        SymbolPreviewTile(symbolName: index == 0 ? "person.2.fill" : "person.crop.circle.fill", size: previewTileSize)
                    }
                }
            case .videos, .screenRecordings, .proResVideos, .allVideos, .compressedVideos:
                ForEach(videoPreviewItems.prefix(previewLimit), id: \.id) { video in
                    AssetPreviewTile(
                        assetIdentifier: video.assetIdentifier,
                        fallbackSymbolName: "play.rectangle.fill",
                        size: previewTileSize,
                        isVideo: true,
                        durationText: video.durationText,
                        isKeeper: false,
                        isDimmed: video.isSelectedByDefault
                    )
                }
                if videoExtraCount > 0 {
                    MorePreviewTile(count: videoExtraCount, size: previewTileSize)
                }
                if videoPreviewItems.isEmpty {
                    fallbackPhotoTiles
                }
            default:
                ForEach(photoPreviewItems.prefix(previewLimit), id: \.id) { tile in
                    AssetPreviewTile(
                        assetIdentifier: tile.assetIdentifier,
                        fallbackSymbolName: tile.symbolName,
                        size: previewTileSize,
                        isVideo: false,
                        durationText: nil,
                        isKeeper: tile.isKeeper,
                        isDimmed: !tile.isKeeper && cluster.kind != .screenshots
                    )
                }
                if photoExtraCount > 0 {
                    MorePreviewTile(count: photoExtraCount, size: previewTileSize)
                }
                if photoPreviewItems.isEmpty {
                    fallbackPhotoTiles
                }
            }

            Spacer(minLength: 0)
        }
        .padding(8)
        .background(AppPalette.background.opacity(0.46), in: .rect(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(AppPalette.border.opacity(0.42), lineWidth: 1)
        }
    }

    private var fallbackPhotoTiles: some View {
        ForEach(Array(cluster.tiles.prefix(previewLimit).enumerated()), id: \.element.id) { index, tile in
            SymbolPreviewTile(symbolName: tile.symbolName, size: previewTileSize, isKeeper: tile.isKeeper || index == 0)
        }
    }

    private var previewTileSize: CGSize {
        isFeatured ? CGSize(width: 75, height: 88) : CGSize(width: 64, height: 74)
    }

    private var previewLimit: Int { isFeatured ? 3 : 4 }

    private var photoPreviewItems: [PhotoTile] {
        let groupedTiles = cluster.photoGroups.flatMap(\.tiles)
        return groupedTiles.isEmpty ? cluster.tiles : groupedTiles
    }

    private var videoPreviewItems: [VideoCleanupItem] {
        cluster.videoGroups.flatMap(\.videos)
    }

    private var contactPreviewItems: [ContactCleanupItem] {
        cluster.contactGroups.flatMap(\.contacts)
    }

    private var photoExtraCount: Int {
        max(0, photoPreviewItems.count - previewLimit)
    }

    private var videoExtraCount: Int {
        max(0, videoPreviewItems.count - previewLimit)
    }

    private var contactExtraCount: Int {
        max(0, contactPreviewItems.count - previewLimit)
    }

    private var manualCueText: String {
        switch cluster.kind {
        case .videos, .screenRecordings, .proResVideos, .allVideos:
            return "Review each video"
        case .contacts:
            return "Review each group"
        default:
            return "Manual select"
        }
    }

    private var safetyCueText: String {
        switch cluster.kind {
        case .videos, .screenRecordings, .proResVideos, .allVideos:
            return "Compress optional"
        case .compressedVideos:
            return "Original check"
        case .contacts:
            return "No auto merge"
        default:
            return "No auto delete"
        }
    }

    private var title: String {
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

    private var explanation: String {
        switch cluster.kind {
        case .duplicates:
            "Identical copies — safest to clean"
        case .similar:
            "Keep the best shot from each moment"
        case .selfies:
            "Selfies ready for manual selection"
        case .livePhotos:
            "Live Photos can use extra storage"
        case .screenRecordings:
            "Recordings ready for manual review"
        case .bursts:
            "Burst frames to inspect one by one"
        case .screenshots:
            "Receipts, confirmations & old captures"
        case .animated:
            "Animated images ready to review"
        case .rawPhotos:
            "Large RAW originals to inspect"
        case .blurry:
            "Low-focus photos likely safe to review"
        case .videos:
            "Biggest storage savings opportunity"
        case .proResVideos:
            "High-quality ProRes clips to review"
        case .allVideos:
            "Browse every video manually"
        case .compressedVideos:
            "Review videos compressed by Memory Cleaner AI"
        case .contacts:
            "Merge duplicates without losing info"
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

    private var metricChips: [String] {
        switch cluster.kind {
        case .duplicates:
            return [
                "\(groupCountText) groups",
                "\(cluster.itemCount.compactCountFormatted) photos",
                cluster.reclaimableMB.storageFormatted,
                "\(confidenceText) safe"
            ]
        case .similar:
            return [
                "\(groupCountText) groups",
                "\(cluster.itemCount.compactCountFormatted) photos",
                cluster.reclaimableMB.storageFormatted,
                "\(confidenceText) likely extra"
            ]
        case .selfies, .livePhotos, .bursts, .animated, .rawPhotos:
            return [
                "\(cluster.itemCount.compactCountFormatted) photos",
                cluster.reclaimableMB.storageFormatted,
                "Manual Review"
            ]
        case .screenshots:
            return [
                "\(cluster.itemCount.compactCountFormatted) screenshots",
                cluster.reclaimableMB.storageFormatted,
                "\(confidenceText) clutter"
            ]
        case .blurry:
            return [
                "\(cluster.itemCount.compactCountFormatted) photos",
                cluster.reclaimableMB.storageFormatted,
                "\(confidenceText) blurry"
            ]
        case .videos, .screenRecordings, .proResVideos, .allVideos:
            return [
                "\(videoCount.compactCountFormatted) videos",
                videoSavingsText,
                videoReductionText,
                highSavingsLabel
            ].filter { !$0.isEmpty }
        case .compressedVideos:
            return [
                "\(videoCount.compactCountFormatted) compressed",
                "\(cluster.videoSummary.estimatedStorageAfterCompressionMB.storageFormatted) stored",
                "\(cluster.videoSummary.estimatedSavingsMB.storageFormatted) saved",
                "Manage Copies"
            ]
        case .contacts:
            return [
                "\(contactGroupCount.compactCountFormatted) groups",
                "\(contactCount.compactCountFormatted) contacts",
                "\(confidenceText) likely dups"
            ]
        }
    }

    private var groupCountText: String {
        let count = cluster.photoGroups.isEmpty ? max(1, min(cluster.itemCount, cluster.tiles.count)) : cluster.photoGroups.count
        return count.compactCountFormatted
    }

    private var videoCount: Int {
        cluster.videoSummary.largeVideosFound > 0 ? cluster.videoSummary.largeVideosFound : max(cluster.itemCount, videoPreviewItems.count)
    }

    private var contactGroupCount: Int {
        cluster.contactsSummary.duplicateGroupCount > 0 ? cluster.contactsSummary.duplicateGroupCount : max(cluster.contactGroups.count, cluster.itemCount)
    }

    private var contactCount: Int {
        cluster.contactsSummary.contactsReviewed > 0 ? cluster.contactsSummary.contactsReviewed : max(contactPreviewItems.count, cluster.itemCount)
    }

    private var videoSavingsText: String {
        let savings = cluster.videoSummary.estimatedSavingsMB > 0 ? cluster.videoSummary.estimatedSavingsMB : cluster.reclaimableMB
        return savings.storageFormatted
    }

    private var videoReductionText: String {
        let reduction = cluster.videoSummary.estimatedReductionPercent > 0 ? cluster.videoSummary.estimatedReductionPercent : cluster.confidence
        return reduction.formatted(.percent.precision(.fractionLength(0))) + " savings"
    }

    private var highSavingsLabel: String {
        cluster.reclaimableMB >= 1000 || cluster.videoSummary.estimatedSavingsMB >= 1000 ? "High Savings" : ""
    }

    private var confidenceText: String {
        cluster.confidence.formatted(.percent.precision(.fractionLength(0)))
    }

    private func isEmphasisChip(_ chip: String) -> Bool {
        chip.localizedCaseInsensitiveContains("safe") || chip.localizedCaseInsensitiveContains("savings") || chip.localizedCaseInsensitiveContains("likely") || chip.localizedCaseInsensitiveContains("clutter") || chip.localizedCaseInsensitiveContains("blurry")
    }
}

private struct AssetPreviewTile: View {
    let assetIdentifier: String?
    let fallbackSymbolName: String
    let size: CGSize
    let isVideo: Bool
    let durationText: String?
    let isKeeper: Bool
    let isDimmed: Bool
    @State private var thumbnail: UIImage?
    @State private var requestID: PHImageRequestID?
    @State private var didFail: Bool = false

    var body: some View {
        AppPalette.secondaryBackground
            .frame(width: size.width, height: size.height)
            .overlay {
                ZStack {
                    LinearGradient(
                        colors: [AppPalette.acid.opacity(0.18), AppPalette.elevatedBase.opacity(0.92), AppPalette.background.opacity(0.88)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )

                    if let thumbnail {
                        Image(uiImage: thumbnail)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .opacity(isDimmed ? 0.74 : 1)
                            .transition(.opacity.combined(with: .scale(scale: 1.02)))
                            .allowsHitTesting(false)
                    } else {
                        VStack(spacing: 5) {
                            Image(systemName: didFail ? fallbackSymbolName : "sparkle.magnifyingglass")
                                .font(.headline.weight(.black))
                                .foregroundStyle(AppPalette.acid)
                            if didFail || assetIdentifier == nil {
                                Text(isVideo ? "Video" : "Photo")
                                    .font(.system(size: 8, weight: .black, design: .rounded))
                                    .foregroundStyle(AppPalette.secondaryText)
                            }
                        }
                        .padding(5)
                    }
                }
            }
            .clipShape(.rect(cornerRadius: 18, style: .continuous))
            .loadingShimmer(isActive: thumbnail == nil && assetIdentifier != nil && !didFail)
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(isKeeper ? AppPalette.acid : AppPalette.border.opacity(0.58), lineWidth: isKeeper ? 2 : 1)
            }
            .overlay(alignment: .topTrailing) {
                if isKeeper {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .black, design: .rounded))
                        .foregroundStyle(AppPalette.ink)
                        .frame(width: 20, height: 20)
                        .background(AppPalette.actionGradient, in: .circle)
                        .padding(5)
                        .shadow(color: AppPalette.acid.opacity(0.35), radius: 8, y: 4)
                }
            }
            .overlay(alignment: .center) {
                if isVideo {
                    Image(systemName: "play.fill")
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppPalette.ink)
                        .frame(width: 26, height: 26)
                        .background(AppPalette.actionGradient, in: .circle)
                        .shadow(color: AppPalette.acid.opacity(0.34), radius: 9, y: 5)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if let durationText, !durationText.isEmpty {
                    Text(durationText)
                        .font(.system(size: 8, weight: .black, design: .rounded))
                        .foregroundStyle(AppPalette.primaryText)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 3)
                        .background(AppPalette.background.opacity(0.78), in: .capsule)
                        .padding(5)
                }
            }
            .onAppear(perform: loadThumbnail)
            .onDisappear(perform: cancelRequest)
    }

    private func loadThumbnail() {
        guard thumbnail == nil, requestID == nil, let assetIdentifier else { return }
        let result = PHAsset.fetchAssets(withLocalIdentifiers: [assetIdentifier], options: nil)
        guard let asset = result.firstObject else {
            didFail = true
            return
        }

        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        options.isSynchronous = false

        let scale = UIScreen.main.scale
        let targetSize = CGSize(width: size.width * scale * 1.5, height: size.height * scale * 1.5)
        requestID = PhotoLibraryService.thumbnailCachingManager.requestImage(
            for: asset,
            targetSize: targetSize,
            contentMode: .aspectFill,
            options: options
        ) { image, info in
            let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
            Task { @MainActor in
                if let image {
                    thumbnail = image
                    didFail = false
                    if !isDegraded { requestID = nil }
                } else if !isDegraded {
                    didFail = true
                    requestID = nil
                }
            }
        }
    }

    private func cancelRequest() {
        if let requestID {
            PhotoLibraryService.thumbnailCachingManager.cancelImageRequest(requestID)
            self.requestID = nil
        }
    }
}

private struct SymbolPreviewTile: View {
    let symbolName: String
    let size: CGSize
    var isKeeper: Bool = false

    var body: some View {
        AppPalette.secondaryBackground
            .frame(width: size.width, height: size.height)
            .overlay {
                LinearGradient(
                    colors: [AppPalette.acid.opacity(0.18), AppPalette.elevatedBase.opacity(0.86), AppPalette.background.opacity(0.92)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
            .overlay {
                Image(systemName: symbolName)
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                    .shadow(color: AppPalette.acid.opacity(0.28), radius: 8, y: 4)
            }
            .clipShape(.rect(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(isKeeper ? AppPalette.acid : AppPalette.border.opacity(0.58), lineWidth: isKeeper ? 2 : 1)
            }
    }
}

private struct MorePreviewTile: View {
    let count: Int
    let size: CGSize

    var body: some View {
        AppPalette.elevatedBase.opacity(0.82)
            .frame(width: size.width, height: size.height)
            .overlay {
                VStack(spacing: 4) {
                    Text("+\(count.compactCountFormatted)")
                        .font(.system(size: 17, weight: .black, design: .rounded).width(.condensed))
                        .foregroundStyle(AppPalette.acid)
                    Text("more")
                        .font(.system(size: 8, weight: .black, design: .rounded))
                        .foregroundStyle(AppPalette.secondaryText)
                }
            }
            .clipShape(.rect(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(AppPalette.acid.opacity(0.28), lineWidth: 1)
            }
    }
}

private struct ContactAvatarPreview: View {
    let contact: ContactCleanupItem
    let size: CGSize
    let showsName: Bool

    var body: some View {
        VStack(spacing: 5) {
            ContactAvatarImage(contact: contact, size: min(size.width, 58), isHighlighted: contact.isKeeper)

            if showsName {
                Text(contact.displayName)
                    .font(.system(size: 8, weight: .black, design: .rounded))
                    .foregroundStyle(AppPalette.secondaryText)
                    .lineLimit(1)
                    .frame(width: size.width)
            }
        }
        .frame(width: size.width, height: size.height)
        .background(AppPalette.background.opacity(0.44), in: .rect(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(contact.isKeeper ? AppPalette.acid : AppPalette.border.opacity(0.50), lineWidth: contact.isKeeper ? 2 : 1)
        }
    }
}

private struct MetricChipView: View {
    let text: String
    let isHighlighted: Bool

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(isHighlighted ? AppPalette.acid : AppPalette.yellowGlow.opacity(0.85))
                .frame(width: 5, height: 5)
            Text(text)
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundStyle(isHighlighted ? AppPalette.acid : AppPalette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isHighlighted ? AppPalette.acid.opacity(0.12) : AppPalette.elevatedBase.opacity(0.66), in: .capsule)
        .overlay {
            Capsule()
                .stroke(isHighlighted ? AppPalette.acid.opacity(0.32) : AppPalette.border.opacity(0.52), lineWidth: 1)
        }
    }
}

private struct ReviewSafetyInfoCard: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Image(systemName: icon)
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(width: 34, height: 34)
                .background(AppPalette.acid.opacity(0.12), in: .circle)

            Text(title)
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.primaryText)
                .lineLimit(2)

            Text(message)
                .font(.caption2.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
        .background(AppPalette.background.opacity(0.42), in: .rect(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppPalette.border.opacity(0.46), lineWidth: 1)
        }
    }
}
