import SwiftUI
import Photos
import UIKit
import AVKit

struct ReviewSheetView: View {
    let cluster: CleanerCluster
    let viewModel: CleanerViewModel
    let purchaseManager: PurchaseManager
    @State private var selectedTileIDs: Set<String>
    @State private var selectedContactIDs: Set<String>
    @State private var selectedVideoIDs: Set<String>
    @State private var previewPhotoContext: PhotoPreviewContext?
    @State private var previewVideo: VideoCleanupItem?
    @State private var activeContactMergePreview: ContactMergePreview?
    @State private var pendingContactDelete: PendingContactDelete?
    @State private var isShowingContactDeleteConfirmation: Bool = false
    @State private var contactOperationNotice: ContactOperationNotice?
    @State private var contactOperationError: ContactOperationError?
    @State private var isUpdatingContacts: Bool = false
    @State private var removedContactIdentifiers: Set<String> = []
    @State private var photoKeeperOverrides: [String: String] = [:]
    @State private var noKeeperPhotoGroupIDs: Set<String> = []
    @State private var userKeptPhotoIDs: Set<String> = []
    @State private var activeBulkContactMergePreview: ContactBulkMergePreview?
    @State private var isPhotoGridPreparing: Bool = true
    @State private var isVideoSectionPreparing: Bool = false
    @State private var isContactSectionPreparing: Bool = false
    @State private var isShowingVideoCompressionPreview: Bool = false
    @State private var isCompressingBatchVideos: Bool = false
    @State private var batchCompressionProgress: BatchVideoCompressionProgressState?
    @State private var compressionErrorMessage: String?
    @State private var isShowingSortSheet: Bool = false
    @State private var isShowingRecentlyDeletedGuide: Bool = false
    @State private var isShowingPaywall: Bool = false
    @State private var pendingDeleteRequest: MediaDeletionRequest?
    @State private var cleanupCompletionNotice: MediaCleanupCompletionNotice?
    @State private var deleteErrorNotice: MediaDeletionErrorNotice?
    @State private var failedDeleteRequest: MediaDeletionRequest?
    @State private var isDeletingMedia: Bool = false
    @State private var deletedMediaAssetIDs: Set<String> = []
    @State private var invalidMediaAssetIDs: Set<String> = []
    @State private var inaccessiblePhotoSkipCount: Int = 0
    @State private var compressionLevel: VideoCompressionLevel = .balanced
    @State private var activeSortOption: ReviewSortOption
    @Environment(\.dismiss) private var dismiss

    init(cluster: CleanerCluster, viewModel: CleanerViewModel, purchaseManager: PurchaseManager) {
        self.cluster = cluster
        self.viewModel = viewModel
        self.purchaseManager = purchaseManager
        let tiles = cluster.photoGroups.isEmpty ? cluster.tiles : cluster.photoGroups.flatMap(\.tiles)
        let contacts = cluster.contactGroups.flatMap(\.contacts)
        let videos = cluster.videoGroups.flatMap(\.videos)
        let defaultTileIDs = cluster.kind.isManualPhotoReview ? Set<String>() : Set(tiles.filter { !$0.isKeeper && !$0.isFavorite }.map(\.id))
        let defaultContactIDs = Set<String>()
        let defaultVideoIDs = Set<String>()
        _selectedTileIDs = State(initialValue: viewModel.photoSelection(for: cluster.id, defaultIDs: defaultTileIDs))
        _selectedContactIDs = State(initialValue: viewModel.contactSelection(for: cluster.id, defaultIDs: defaultContactIDs))
        _selectedVideoIDs = State(initialValue: viewModel.videoSelection(for: cluster.id, defaultIDs: defaultVideoIDs))
        _isPhotoGridPreparing = State(initialValue: cluster.kind != .contacts && !cluster.kind.isVideoReview && tiles.contains { $0.assetIdentifier != nil })
        _isVideoSectionPreparing = State(initialValue: cluster.kind.isVideoReview && !videos.isEmpty)
        _isContactSectionPreparing = State(initialValue: cluster.kind == .contacts && !cluster.contactGroups.isEmpty)
        _activeSortOption = State(initialValue: Self.persistedSortOption(for: cluster.kind))
    }

    var body: some View {
        reviewLifecycleView
    }

    private var reviewLifecycleView: some View {
        reviewAlertView
            .tint(AppPalette.acid)
            .sensoryFeedback(.selection, trigger: selectedTileIDs.count)
            .sensoryFeedback(.selection, trigger: selectedContactIDs.count)
            .sensoryFeedback(.selection, trigger: selectedVideoIDs.count)
            .onChange(of: selectedTileIDs) { _, newValue in
                viewModel.savePhotoSelection(newValue, for: cluster.id)
            }
            .onChange(of: selectedContactIDs) { _, newValue in
                viewModel.saveContactSelection(newValue, for: cluster.id)
            }
            .onChange(of: selectedVideoIDs) { _, newValue in
                viewModel.saveVideoSelection(newValue, for: cluster.id)
            }
            .onDisappear {
                CompressionWakeLock.release("batch-compression")
            }
            .task(id: cluster.id) {
                await prepareReviewMediaForDisplay()
            }
            .onChange(of: invalidMediaAssetIDs) { _, _ in
                pruneInvalidSelections()
            }
    }

    private var reviewAlertView: some View {
        reviewMediaPresentationView
            .alert(
                "Delete This Contact?",
                isPresented: $isShowingContactDeleteConfirmation
            ) {
                Button("Cancel", role: .cancel) { pendingContactDelete = nil }
                Button("Delete Contact", role: .destructive) {
                    guard let pendingContactDelete else { return }
                    performContactDelete(pendingContactDelete.contact)
                    self.pendingContactDelete = nil
                }
            } message: {
                Text("This will delete only this contact from your Contacts app. This contact’s information will not be merged. This action may sync across your accounts if contacts syncing is enabled.")
            }
            .alert(
                contactOperationNotice?.title ?? "Contacts Updated",
                isPresented: contactOperationNoticeBinding
            ) {
                Button("Done", role: .cancel) { contactOperationNotice = nil }
            } message: {
                Text(contactOperationNotice?.message ?? "Your selected contacts were updated successfully.")
            }
            .alert(
                contactOperationError?.title ?? "Could Not Update Contacts",
                isPresented: contactOperationErrorBinding
            ) {
                if contactOperationError?.canOpenSettings == true {
                    Button("Open Settings") {
                        contactOperationError = nil
                        handleContactsPermissionAction()
                    }
                }
                Button("Cancel", role: .cancel) { contactOperationError = nil }
            } message: {
                Text(contactOperationError?.message ?? "Your contacts were not changed. Please check Contacts permission and try again.")
            }
            .alert(
                "Compression Failed",
                isPresented: compressionErrorBinding
            ) {
                Button("OK", role: .cancel) { compressionErrorMessage = nil }
            } message: {
                Text(compressionErrorMessage ?? "Please try again.")
            }
            .alert(
                deleteErrorNotice?.title ?? "Could Not Delete Items",
                isPresented: deleteErrorBinding
            ) {
                if let failedDeleteRequest {
                    Button("Try Again") {
                        let request = failedDeleteRequest
                        deleteErrorNotice = nil
                        self.failedDeleteRequest = nil
                        confirmDeletionRequest(request)
                    }
                }
                if deleteErrorNotice?.canUpdatePhotoAccess == true {
                    Button("Update Photo Access") {
                        deleteErrorNotice = nil
                        failedDeleteRequest = nil
                        openPhotoSettings()
                    }
                }
                Button("Cancel", role: .cancel) {
                    deleteErrorNotice = nil
                    failedDeleteRequest = nil
                }
            } message: {
                Text(deleteErrorNotice?.message ?? "Memory Cleaner AI could not move these items to Recently Deleted. Your photos/videos were not changed.")
            }
            .alert(
                "Some Items Were Skipped",
                isPresented: inaccessiblePhotoSkipBinding
            ) {
                Button("OK", role: .cancel) { inaccessiblePhotoSkipCount = 0 }
            } message: {
                Text("\(inaccessiblePhotoSkipCount) selected items could not be accessed and were removed from this cleanup selection. They were skipped and will not be included in cleanup actions.")
            }
    }

    private var reviewMediaPresentationView: some View {
        reviewContactPresentationView
            .sheet(isPresented: $isShowingVideoCompressionPreview) {
                videoCompressionPreviewSheet
            }
            .sheet(item: $pendingDeleteRequest) { request in
                mediaDeletionConfirmationSheet(for: request)
            }
            .sheet(item: $cleanupCompletionNotice) { notice in
                cleanupCompletionSheet(for: notice)
            }
            .sheet(isPresented: $isShowingRecentlyDeletedGuide) {
                RecentlyDeletedGuideSheet(onOpenPhotos: openPhotosApp)
                    .presentationDetents([.medium, .large])
                    .presentationContentInteraction(.scrolls)
            }
            .sheet(isPresented: $isShowingPaywall) {
                PaywallView(purchaseManager: purchaseManager)
                    .presentationDetents([.large])
            }
    }

    private var reviewContactPresentationView: some View {
        reviewPreviewPresentationView
            .sheet(item: $activeContactMergePreview) { preview in
                contactMergePreviewSheet(for: preview)
            }
            .sheet(item: $activeBulkContactMergePreview) { bulkPreview in
                contactBulkMergePreviewSheet(for: bulkPreview)
            }
    }

    private var reviewPreviewPresentationView: some View {
        reviewChromeView
            .sheet(isPresented: $isShowingSortSheet) {
                sortReviewSheet
            }
            .sheet(item: $previewPhotoContext) { context in
                photoPreviewSheet(for: context)
            }
            .fullScreenCover(item: $previewVideo) { video in
                videoDetailsSheet(for: video)
            }
    }

    private var reviewChromeView: some View {
        reviewBaseView
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom) {
                bottomActionBar
            }
    }

    private var reviewBaseView: some View {
        ZStack {
            sheetBackground

            VStack(spacing: 0) {
                fixedReviewHeader
                    .zIndex(2)

                ScrollView {
                    LazyVStack(spacing: 22) {
                        reviewContent
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 14)
                    .padding(.bottom, 34)
                }
                .scrollIndicators(.hidden)
            }

            if isDeletingMedia {
                MediaDeletionProgressOverlay()
                    .zIndex(5)
            }

            if isUpdatingContacts {
                ContactOperationProgressOverlay()
                    .zIndex(6)
            }
        }
    }

    @ViewBuilder
    private var bottomActionBar: some View {
        if isContactsCluster {
            contactsActionBar
        } else if isCompressedVideoCluster {
            compressedVideoActionBar
        } else if isVideoCluster {
            videoActionBar
        } else {
            actionBar
        }
    }

    private var sortReviewSheet: some View {
        SortReviewSheetView(
            kind: cluster.kind,
            selectedOption: activeSort,
            onSelect: applySortOption
        )
        .presentationDetents([.medium, .large])
        .presentationContentInteraction(.scrolls)
    }

    private func photoPreviewSheet(for context: PhotoPreviewContext) -> some View {
        PhotoPreviewSheetView(
            context: context,
            sectionLabel: navigationTitle,
            isSelected: selectedTileIDs.contains(context.tile.id),
            onKeepPhoto: { keepPhoto(context) },
            onSelectForDeletion: { selectPhotoForDeletion(from: context) },
            onMakeBestResult: { makeBestResult(from: context) },
            onRequestDeleteBestResult: { requestBestResultDeletion(from: context) },
            onUnavailable: { assetIdentifier in
                markMediaUnavailable(assetIdentifier)
                previewPhotoContext = nil
            }
        )
        .presentationDetents([.large])
        .presentationContentInteraction(.scrolls)
    }

    private func videoDetailsSheet(for video: VideoCleanupItem) -> some View {
        VideoDetailsView(
            video: video,
            viewModel: viewModel,
            isSelected: selectedVideoIDs.contains(video.id),
            initialCompressionLevel: compressionLevel,
            onClose: { previewVideo = nil },
            onToggleSelection: { toggle(video) },
            onCompressionSaved: { result, moveOriginalToRecentlyDeleted in
                viewModel.recordCompressedVideoResult(result, moveOriginalToRecentlyDeleted: moveOriginalToRecentlyDeleted)
            },
            onUnavailable: { assetIdentifier in
                markMediaUnavailable(assetIdentifier)
                previewVideo = nil
            }
        )
    }

    private func contactMergePreviewSheet(for preview: ContactMergePreview) -> some View {
        ContactMergePreviewSheetView(
            preview: preview,
            mode: .singleGroup,
            onConfirm: {
                activeContactMergePreview = nil
                performContactMerge(preview)
            }
        )
        .presentationDetents([.large])
        .presentationContentInteraction(.scrolls)
    }

    private func contactBulkMergePreviewSheet(for bulkPreview: ContactBulkMergePreview) -> some View {
        ContactBulkMergePreviewSheetView(
            bulkPreview: bulkPreview,
            onReviewGroup: { preview in
                activeBulkContactMergePreview = nil
                activeContactMergePreview = preview
            },
            onConfirm: {
                activeBulkContactMergePreview = nil
                performBulkContactMerge(bulkPreview)
            }
        )
        .presentationDetents([.large])
        .presentationContentInteraction(.scrolls)
    }

    private var videoCompressionPreviewSheet: some View {
        VideoCompressionPreviewSheet(
            videos: selectedVideos,
            compressionLevel: compressionLevel,
            compressedSizeProvider: compressedSizeMB(for:),
            isCompressing: isCompressingBatchVideos,
            progressState: batchCompressionProgress,
            onKeepBoth: {
                completeVideoCompression(moveOriginalToRecentlyDeleted: false)
            },
            onReplaceOriginal: {
                completeVideoCompression(moveOriginalToRecentlyDeleted: true)
            }
        )
        .presentationDetents([.large])
        .presentationContentInteraction(.scrolls)
    }

    private func mediaDeletionConfirmationSheet(for request: MediaDeletionRequest) -> some View {
        MediaDeletionConfirmationSheet(
            request: request,
            isDeleting: isDeletingMedia,
            onCancel: { pendingDeleteRequest = nil },
            onConfirm: { confirmDeletionRequest(request) },
            onOpenPhotos: openPhotosApp
        )
        .presentationDetents([.large])
        .presentationContentInteraction(.scrolls)
    }

    private func cleanupCompletionSheet(for notice: MediaCleanupCompletionNotice) -> some View {
        MediaCleanupCompletionSheet(
            notice: notice,
            onOpenPhotos: openPhotosApp,
            onDone: { finishCleanupCompletion(notice) }
        )
        .presentationDetents([.medium, .large])
        .presentationContentInteraction(.scrolls)
    }

    private var contactOperationNoticeBinding: Binding<Bool> {
        Binding(
            get: { contactOperationNotice != nil },
            set: { newValue in
                if !newValue { contactOperationNotice = nil }
            }
        )
    }

    private var contactOperationErrorBinding: Binding<Bool> {
        Binding(
            get: { contactOperationError != nil },
            set: { newValue in
                if !newValue { contactOperationError = nil }
            }
        )
    }

    private var compressionErrorBinding: Binding<Bool> {
        Binding(
            get: { compressionErrorMessage != nil },
            set: { newValue in
                if !newValue { compressionErrorMessage = nil }
            }
        )
    }

    private var deleteErrorBinding: Binding<Bool> {
        Binding(
            get: { deleteErrorNotice != nil },
            set: { newValue in
                if !newValue {
                    deleteErrorNotice = nil
                    failedDeleteRequest = nil
                }
            }
        )
    }

    private var inaccessiblePhotoSkipBinding: Binding<Bool> {
        Binding(
            get: { inaccessiblePhotoSkipCount > 0 },
            set: { newValue in
                if !newValue { inaccessiblePhotoSkipCount = 0 }
            }
        )
    }

    private func prepareReviewMediaForDisplay() async {
        if isContactsCluster {
            await prepareContactSectionForDisplay()
            return
        }

        await validateVisibleMediaAssets()

        if isVideoCluster || isCompressedVideoCluster {
            await prepareVideoSectionForDisplay()
            return
        }

        guard rawDisplayTiles.contains(where: { $0.assetIdentifier != nil }) else {
            isPhotoGridPreparing = false
            return
        }

        isPhotoGridPreparing = true
        try? await Task.sleep(for: .milliseconds(140))
        withAnimation(.smooth(duration: 0.22)) {
            isPhotoGridPreparing = false
        }
    }

    private func prepareContactSectionForDisplay() async {
        guard !activeContactGroups.isEmpty else {
            isContactSectionPreparing = false
            return
        }
        isContactSectionPreparing = true
        try? await Task.sleep(for: .milliseconds(120))
        withAnimation(.smooth(duration: 0.20)) {
            isContactSectionPreparing = false
        }
    }

    private func prepareVideoSectionForDisplay() async {
        let hasVideoContent = isCompressedVideoCluster ? !accessibleCompressedVideoRecords.isEmpty : !activeVideoGroups.isEmpty
        guard hasVideoContent else {
            isVideoSectionPreparing = false
            return
        }
        isVideoSectionPreparing = true
        try? await Task.sleep(for: .milliseconds(140))
        withAnimation(.smooth(duration: 0.20)) {
            isVideoSectionPreparing = false
        }
    }

    private var sheetBackground: some View {
        ZStack {
            LinearGradient(
                colors: [AppPalette.secondaryBackground, AppPalette.background, AppPalette.void, .black],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [AppPalette.acid.opacity(0.28), .clear],
                center: .topTrailing,
                startRadius: 24,
                endRadius: 330
            )
            RadialGradient(
                colors: [AppPalette.yellowGlow.opacity(0.10), .clear],
                center: .bottomLeading,
                startRadius: 18,
                endRadius: 280
            )
        }
        .ignoresSafeArea()
    }

    @ViewBuilder
    private var reviewContent: some View {
        if isContactsCluster {
            if !viewModel.contactAccess.canRead {
                contactsPermissionCard
                    .contentReveal(delay: 0.02)
            }

            contactsSummaryCard

            if !viewModel.contactAccess.canRead {
                EmptyView()
            } else if isContactSectionPreparing {
                SectionLoadingCardView(title: "Loading duplicate contact groups", rowCount: min(max(cluster.contactGroups.count, 3), 6), showsHeader: true, showsMetricPills: false)
            } else if activeContactGroups.isEmpty {
                contactsEmptyState
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            } else {
                contactGroupedResults
            }

            contactsSafetyCard
        } else if isVideoCluster {
            if isCompressedVideoCluster {
                compressedVideoSummaryCard

                if accessibleCompressedVideoRecords.isEmpty {
                    compressedVideoEmptyState
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                } else if isVideoSectionPreparing {
                    SectionLoadingCardView(title: "Loading compressed video records", rowCount: min(max(accessibleCompressedVideoRecords.count, 3), 6), showsHeader: true, showsMetricPills: false)
                } else {
                    compressedVideoManagementList
                }

                compressedVideoSafetyCard
            } else {
                if viewModel.access == .limited {
                    videoLimitedPermissionCard
                        .contentReveal(delay: 0.02)
                }

                videoSummaryCard
                compressionLevelSelector
                videoCompressionEducationCard

                if !viewModel.access.canRead {
                    EmptyView()
                } else if isVideoSectionPreparing {
                    SectionLoadingCardView(title: "Loading local video thumbnails", rowCount: min(max(activeVideoGroups.flatMap(\.videos).count, 3), 6), showsHeader: true, showsMetricPills: false)
                } else if activeVideoGroups.isEmpty {
                    videoEmptyState
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                } else {
                    videoGroupedResults
                }

                videoSafetyCard
            }
        } else {
            if viewModel.access == .limited {
                limitedPermissionCard
                    .contentReveal(delay: 0.02)
            }

            summaryCard

            if isPhotoGridPreparing {
                PhotoGridLoadingView(tileCount: max(6, displayTileCount))
                    .transition(.opacity.combined(with: .scale(scale: 0.985, anchor: .top)))
            } else if hasNoRealResults {
                emptyState
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            } else if cluster.kind.isManualPhotoReview {
                manualPhotoReviewResults
            } else if cluster.photoGroups.isEmpty {
                photoGrid
            } else {
                groupedResults
            }

            safetyCard
        }
    }

    private var fixedReviewHeader: some View {
        fullScreenHeader
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 8)
            .background {
                LinearGradient(
                    colors: [
                        AppPalette.void.opacity(0.96),
                        AppPalette.background.opacity(0.88),
                        AppPalette.background.opacity(0.58),
                        .clear
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea(edges: .top)
            }
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(AppPalette.acid.opacity(0.12))
                    .frame(height: 1)
                    .padding(.horizontal, 32)
                    .blur(radius: 0.5)
            }
    }

    private var fullScreenHeader: some View {
        HStack(alignment: .center, spacing: 10) {
            Button {
                viewModel.selectedCluster = nil
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                    .frame(width: 46, height: 46)
                    .premiumGlassControl(cornerRadius: 23)
            }
            .buttonStyle(PremiumPressButtonStyle())
            .accessibilityLabel("Back to Review Queue")

            AppLogoHomeButton(action: {
                withAnimation(.snappy(duration: 0.22)) {
                    viewModel.goToCleanHome()
                }
            }, size: 42, cornerRadius: 15)

            VStack(alignment: .leading, spacing: 3) {
                Text(navigationTitle)
                    .font(.system(.title2, weight: .black).width(.compressed))
                    .foregroundStyle(AppPalette.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                Text("Sort: \(activeSort.shortTitle(for: cluster.kind))")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Button {
                isShowingSortSheet = true
            } label: {
                Label("Sort", systemImage: "arrow.up.arrow.down")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.ink)
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .frame(height: 46)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 23, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 23, style: .continuous).stroke(AppPalette.primaryText.opacity(0.18), lineWidth: 1) }
                    .shadow(color: AppPalette.acid.opacity(0.22), radius: 12, y: 7)
            }
            .buttonStyle(PremiumPressButtonStyle())
            .accessibilityLabel("Sort review results")
        }
        .padding(14)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(AppPalette.acid.opacity(0.16))
                .frame(width: 150, height: 150)
                .blur(radius: 32)
                .offset(x: 66, y: -76)
        }
        .memoryCard(cornerRadius: 28)
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Review before deleting")
                        .font(.system(.title2, weight: .black).width(.compressed))
                        .foregroundStyle(AppPalette.primaryText)
                    Text(summarySubtitle)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineSpacing(2)
                }
                Spacer()
                Text(selectedStorageMB.storageFormatted)
                    .font(.system(.headline, weight: .black).width(.condensed))
                    .foregroundStyle(AppPalette.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(AppPalette.actionGradient, in: .capsule)
                    .shadow(color: AppPalette.acid.opacity(0.24), radius: 12, y: 7)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 118), spacing: 10)], spacing: 10) {
                metric(photoGroupMetricTitle, value: "\(cluster.photoGroups.count)")
                metric(photoReviewedMetricTitle, value: "\(reviewedPhotoCount.compactCountFormatted)")
                metric("Selected for Deletion", value: "\(selectedTileIDs.count.compactCountFormatted)")
                metric(photoKeepMetricTitle, value: "\(recommendedKeepCount.compactCountFormatted)")
            }
        }
        .padding(18)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(AppPalette.acid.opacity(0.20))
                .frame(width: 160, height: 160)
                .blur(radius: 34)
                .offset(x: 62, y: -70)
        }
        .memoryCard(cornerRadius: 30)
    }

    private var manualPhotoReviewResults: some View {
        LazyVStack(alignment: .leading, spacing: 16) {
            manualPhotoReviewGuide
            photoGrid
        }
    }

    private var manualPhotoReviewGuide: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "hand.tap.fill")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.ink)
                    .frame(width: 44, height: 44)
                    .background(AppPalette.actionGradient, in: .circle)
                    .shadow(color: AppPalette.acid.opacity(0.22), radius: 12, y: 7)

                VStack(alignment: .leading, spacing: 5) {
                    Text("Manual photo review")
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                    Text("Nothing is selected automatically. Scroll down, tap any item to preview it, and select only the photos you want to move to Recently Deleted.")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineSpacing(2)
                }
            }

            if !selectedTileIDs.isEmpty {
                Button("Deselect All Selected Photos") {
                    withAnimation(.snappy) {
                        selectedTileIDs.removeAll()
                    }
                }
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .premiumGlassControl(cornerRadius: 22)
                .buttonStyle(PremiumPressButtonStyle())
            }
        }
        .padding(16)
        .memoryCard(cornerRadius: 26)
    }

    private var groupedResults: some View {
        LazyVStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Button("Deselect All") {
                    withAnimation(.snappy) {
                        selectedTileIDs.removeAll()
                    }
                }
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .premiumGlassControl(cornerRadius: 22)
                .buttonStyle(PremiumPressButtonStyle())

                if !cluster.kind.isManualPhotoReview {
                    Button("Select Recommended") {
                        withAnimation(.snappy) {
                            selectedTileIDs = recommendedDeletionIDs
                        }
                    }
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 22, style: .continuous))
                    .shadow(color: AppPalette.acid.opacity(0.22), radius: 14, y: 8)
                    .buttonStyle(PremiumPressButtonStyle())
                }
            }

            ForEach(Array(sortedPhotoGroups.enumerated()), id: \.element.id) { index, group in
                SimilarPhotoGroupView(
                    group: group,
                    effectiveKeeperID: effectiveKeeperID(for: group),
                    selectedTileIDs: $selectedTileIDs,
                    userKeptTileIDs: userKeptTileIDs,
                    onPreview: { tile in
                        previewPhotoContext = photoPreviewContext(for: tile, in: group)
                    },
                    onToggleSelection: { tile in
                        toggle(tile, in: group)
                    },
                    onUnavailable: { assetIdentifier in
                        markMediaUnavailable(assetIdentifier)
                    }
                )
                .contentReveal(delay: min(0.16, Double(index) * 0.018))
            }
        }
    }

    private var photoGrid: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 168), spacing: 14)], spacing: 16) {
            ForEach(displayTiles) { tile in
                PhotoReviewTileView(
                    tile: tile,
                    isBestResult: tile.isKeeper && !selectedTileIDs.contains(tile.id),
                    isUserKept: userKeptTileIDs.contains(tile.id) && !selectedTileIDs.contains(tile.id),
                    isSelected: selectedTileIDs.contains(tile.id),
                    onPreview: { previewPhotoContext = photoPreviewContext(for: tile, in: nil) },
                    onToggleSelection: { toggle(tile) },
                    onUnavailable: { assetIdentifier in
                        markMediaUnavailable(assetIdentifier)
                    }
                )
            }
        }
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    private var limitedPermissionCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.lock.fill")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 44, height: 44)
                .background(AppPalette.actionGradient, in: .circle)
                .shadow(color: AppPalette.acid.opacity(0.24), radius: 12, y: 7)

            VStack(alignment: .leading, spacing: 6) {
                Text("Limited Photo Access")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Text("Memory Cleaner AI can only scan the photos you allowed. Grant full photo access to scan your entire library.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineSpacing(2)
                Button("Update Photo Access") {
                    openPhotoSettings()
                }
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(minHeight: 44)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .memoryCard(cornerRadius: 26)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 42, weight: .black))
                .foregroundStyle(AppPalette.acid)
                .shadow(color: AppPalette.acid.opacity(0.48), radius: 18)
            Text(photoEmptyTitle)
                .font(.system(.title3, weight: .black).width(.compressed))
                .foregroundStyle(AppPalette.primaryText)
            Text(photoEmptyMessage)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
            Button("Scan Again") {
                viewModel.startScanFromUserAction()
            }
            .font(.headline.weight(.black))
            .foregroundStyle(AppPalette.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(AppPalette.actionGradient, in: .rect(cornerRadius: 27, style: .continuous))
            .shadow(color: AppPalette.acid.opacity(0.24), radius: 16, y: 9)
            .buttonStyle(PremiumPressButtonStyle())
        }
        .padding(22)
        .memoryCard(cornerRadius: 30)
    }

    private var safetyCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "hand.raised.fill")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 44, height: 44)
                .background(AppPalette.actionGradient, in: .circle)
                .shadow(color: AppPalette.acid.opacity(0.22), radius: 12, y: 7)
            VStack(alignment: .leading, spacing: 3) {
                Text("Safe cleanup")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Text("The best shot is pinned. Before anything is removed, you’ll see a Recently Deleted warning and confirm the action.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
            }
            Spacer()
        }
        .padding(16)
        .memoryCard(cornerRadius: 24)
    }

    private var actionBar: some View {
        VStack(spacing: 10) {
            HStack {
                Text("\(selectedTileIDs.count.compactCountFormatted) selected for deletion")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Spacer()
                Text("\(selectedStorageMB.storageFormatted) Can Be Freed")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                    .contentTransition(.numericText())
            }

            Button(role: .destructive) {
                gatePremium { completePhotoReviewSafely() }
            } label: {
                Label("Move \(selectedTileIDs.count) items to Recently Deleted", systemImage: "trash.fill")
                    .font(.headline.weight(.black))
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .foregroundStyle(AppPalette.primaryText)
                    .background(
                        LinearGradient(
                            colors: [AppPalette.danger, Color(red: 0.72, green: 0.05, blue: 0.03)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: .rect(cornerRadius: 28, style: .continuous)
                    )
                    .overlay { RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(AppPalette.primaryText.opacity(0.16), lineWidth: 1) }
                    .shadow(color: AppPalette.danger.opacity(0.28), radius: 18, y: 10)
            }
            .buttonStyle(PremiumPressButtonStyle())
            .disabled(selectedTileIDs.isEmpty || isDeletingMedia)
            .opacity((selectedTileIDs.isEmpty || isDeletingMedia) ? 0.46 : 1)

            Button("Keep everything") {
                withAnimation(.snappy) {
                    selectedTileIDs.removeAll()
                }
            }
            .font(.footnote.weight(.black))
            .foregroundStyle(AppPalette.acid)
            .frame(minHeight: 44)
            .disabled(isDeletingMedia)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(AppPalette.background.opacity(0.88))
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(AppPalette.brightStroke.opacity(0.32))
                .frame(height: 1)
        }
    }

    private var videoSummaryCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Review before compressing")
                        .font(.system(.title2, weight: .black).width(.compressed))
                        .foregroundStyle(AppPalette.primaryText)
                    Text(videoSummarySubtitle)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineSpacing(2)
                }
                Spacer()
                reductionRing
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 118), spacing: 10)], spacing: 10) {
                metric("Videos Scanned", value: "\(cluster.videoSummary.videosScanned.compactCountFormatted)")
                metric("Large Videos Found", value: "\(cluster.videoSummary.largeVideosFound.compactCountFormatted)")
                metric("Manually Selected", value: "\(selectedVideoIDs.count.compactCountFormatted)")
                metric("Original Storage Size", value: selectedOriginalVideoMB.storageFormatted)
                metric("Selected Savings", value: selectedVideoSavingsMB.storageFormatted)
                metric("Estimated Reduction", value: selectedVideoReduction.formatted(.percent.precision(.fractionLength(0))))
            }
        }
        .padding(18)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(AppPalette.acid.opacity(0.20))
                .frame(width: 170, height: 170)
                .blur(radius: 36)
                .offset(x: 66, y: -76)
        }
        .memoryCard(cornerRadius: 30)
    }

    private var reductionRing: some View {
        ZStack {
            Circle()
                .stroke(AppPalette.border.opacity(0.56), lineWidth: 8)
            Circle()
                .trim(from: 0, to: min(0.98, selectedVideoReduction))
                .stroke(AppPalette.acid, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: AppPalette.acid.opacity(0.42), radius: 10)
                .animation(.smooth(duration: 0.28), value: selectedVideoReduction)
            Text(selectedVideoReduction.formatted(.percent.precision(.fractionLength(0))))
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.primaryText)
                .contentTransition(.numericText())
        }
        .frame(width: 68, height: 68)
    }

    private var compressionLevelSelector: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Compression Level")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.primaryText)

            VStack(spacing: 8) {
                ForEach(VideoCompressionLevel.allCases, id: \.self) { level in
                    Button {
                        withAnimation(.snappy(duration: 0.18)) {
                            compressionLevel = level
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: compressionLevel == level ? "checkmark.circle.fill" : "circle")
                                .font(.headline.weight(.black))
                                .foregroundStyle(compressionLevel == level ? AppPalette.acid : AppPalette.secondaryText)
                                .symbolEffect(.pulse, value: compressionLevel == level)
                            Text(level.rawValue)
                                .font(.caption.weight(.black))
                                .foregroundStyle(AppPalette.primaryText)
                            Spacer()
                        }
                        .padding(13)
                        .background(compressionLevel == level ? AppPalette.acid.opacity(0.12) : AppPalette.background.opacity(0.42), in: .rect(cornerRadius: 20, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .stroke(compressionLevel == level ? AppPalette.acid : AppPalette.border.opacity(0.52), lineWidth: compressionLevel == level ? 2 : 1)
                        }
                    }
                    .buttonStyle(PremiumPressButtonStyle())
                }
            }
        }
        .padding(16)
        .memoryCard(cornerRadius: 26)
    }

    private var videoGroupedResults: some View {
        LazyVStack(alignment: .leading, spacing: 16) {
            manualVideoReviewGuide

            ForEach(Array(sortedVideoGroups.enumerated()), id: \.element.id) { index, group in
                VideoCleanupGroupView(
                    group: group,
                    selectedVideoIDs: $selectedVideoIDs,
                    compressedOriginalIDs: compressedOriginalVideoIDs,
                    compressionLevel: compressionLevel,
                    previewVideo: $previewVideo,
                    onUnavailable: { assetIdentifier in
                        markMediaUnavailable(assetIdentifier)
                    }
                )
                .contentReveal(delay: min(0.16, Double(index) * 0.018))
            }
        }
    }

    private var manualVideoReviewGuide: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "hand.tap.fill")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.ink)
                    .frame(width: 44, height: 44)
                    .background(AppPalette.actionGradient, in: .circle)
                    .shadow(color: AppPalette.acid.opacity(0.22), radius: 12, y: 7)

                VStack(alignment: .leading, spacing: 5) {
                    Text("Manual video review")
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                    Text("No videos are selected automatically. Tap Review on a video to view details, compression size, and estimated time before deciding whether to compress it.")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineSpacing(2)
                }
            }

            if !selectedVideoIDs.isEmpty {
                Button("Deselect All Selected Videos") {
                    withAnimation(.snappy) {
                        selectedVideoIDs.removeAll()
                    }
                }
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .premiumGlassControl(cornerRadius: 22)
                .buttonStyle(PremiumPressButtonStyle())
            }
        }
        .padding(16)
        .memoryCard(cornerRadius: 26)
    }

    private var videoLimitedPermissionCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.lock.fill")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 44, height: 44)
                .background(AppPalette.actionGradient, in: .circle)
                .shadow(color: AppPalette.acid.opacity(0.24), radius: 12, y: 7)

            VStack(alignment: .leading, spacing: 6) {
                Text("Limited Photo Access")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Text("Memory Cleaner AI can only scan the videos you allowed. Grant full photo access to scan your entire video library.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineSpacing(2)
                Button("Update Photo Access") {
                    openPhotoSettings()
                }
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(minHeight: 44)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .memoryCard(cornerRadius: 26)
    }

    private var videoEmptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 42, weight: .black))
                .foregroundStyle(AppPalette.acid)
                .shadow(color: AppPalette.acid.opacity(0.48), radius: 18)
            Text("No Local Large Videos Found")
                .font(.system(.title3, weight: .black).width(.compressed))
                .foregroundStyle(AppPalette.primaryText)
            Text("We did not find accessible local videos available on this device to review.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
            Button("Scan Again") {
                viewModel.startScanFromUserAction()
            }
            .font(.headline.weight(.black))
            .foregroundStyle(AppPalette.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(AppPalette.actionGradient, in: .rect(cornerRadius: 27, style: .continuous))
            .shadow(color: AppPalette.acid.opacity(0.24), radius: 16, y: 9)
            .buttonStyle(PremiumPressButtonStyle())
        }
        .padding(22)
        .memoryCard(cornerRadius: 30)
    }

    private var videoSafetyCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.shield.fill")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 44, height: 44)
                .background(AppPalette.actionGradient, in: .circle)
                .shadow(color: AppPalette.acid.opacity(0.22), radius: 12, y: 7)
            VStack(alignment: .leading, spacing: 3) {
                Text("Safe video cleanup")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Text("Originals are never deleted automatically. Videos start unselected, and each one must be reviewed or selected manually before compression.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
            }
            Spacer()
        }
        .padding(16)
        .memoryCard(cornerRadius: 24)
    }

    private var videoCompressionEducationCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "info.circle.fill")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 44, height: 44)
                .background(AppPalette.actionGradient, in: .circle)
                .shadow(color: AppPalette.acid.opacity(0.22), radius: 12, y: 7)
            VStack(alignment: .leading, spacing: 5) {
                Text("Compression Safety")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Text("Compression creates a smaller copy. Review each video’s size, savings, and estimated compression time first. If you later move the original to Recently Deleted and then empty Recently Deleted, the original quality cannot be restored from the smaller copy.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineSpacing(2)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .memoryCard(cornerRadius: 24)
    }

    private var compressedVideoSummaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Compressed by App")
                        .font(.system(.title2, weight: .black).width(.compressed))
                        .foregroundStyle(AppPalette.primaryText)
                    Text("Manage videos compressed by Memory Cleaner AI. Compare copies, check original status, and decide what to keep.")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineSpacing(2)
                }
                Spacer()
                Text(accessibleCompressedVideoRecords.count.compactCountFormatted)
                    .font(.system(.headline, weight: .black).width(.condensed))
                    .foregroundStyle(AppPalette.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(AppPalette.actionGradient, in: .capsule)
                    .shadow(color: AppPalette.acid.opacity(0.24), radius: 12, y: 7)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 118), spacing: 10)], spacing: 10) {
                metric("Compressed Videos", value: "\(accessibleCompressedVideoRecords.count.compactCountFormatted)")
                metric("Compressed Size", value: accessibleCompressedVideoRecords.reduce(0) { $0 + $1.compressedSizeMB }.storageFormatted)
                metric("Storage Saved", value: accessibleCompressedVideoRecords.reduce(0) { $0 + $1.storageSavedMB }.storageFormatted)
                metric("Originals Kept", value: "\(accessibleCompressedVideoRecords.filter(\.originalStillAvailable).count.compactCountFormatted)")
            }
        }
        .padding(18)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(AppPalette.acid.opacity(0.20))
                .frame(width: 160, height: 160)
                .blur(radius: 34)
                .offset(x: 62, y: -70)
        }
        .memoryCard(cornerRadius: 30)
    }

    private var compressedVideoManagementList: some View {
        LazyVStack(alignment: .leading, spacing: 12) {
            ForEach(accessibleCompressedVideoRecords) { record in
                CompressedVideoRecordRow(
                    record: record,
                    onOpenPhotos: openPhotosApp,
                    onDeleteCompressedCopy: {
                        requestCompressedCopyDeletion(record)
                    }
                )
            }
        }
    }

    private var compressedVideoEmptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "arrow.down.forward.video.fill")
                .font(.system(size: 42, weight: .black))
                .foregroundStyle(AppPalette.acid)
                .shadow(color: AppPalette.acid.opacity(0.48), radius: 18)
            Text("No Compressed Videos Yet")
                .font(.system(.title3, weight: .black).width(.compressed))
                .foregroundStyle(AppPalette.primaryText)
            Text("Videos you compress with Memory Cleaner AI will appear here so you can compare, keep, or remove compressed copies later.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
        }
        .padding(22)
        .memoryCard(cornerRadius: 30)
    }

    private var compressedVideoSafetyCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.shield.fill")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 44, height: 44)
                .background(AppPalette.actionGradient, in: .circle)
                .shadow(color: AppPalette.acid.opacity(0.22), radius: 12, y: 7)
            VStack(alignment: .leading, spacing: 3) {
                Text("Original quality warning")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Text("A compressed video is a smaller copy. If the original is deleted and Recently Deleted is emptied, true original quality cannot be recreated from the compressed copy.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineSpacing(2)
            }
            Spacer()
        }
        .padding(16)
        .memoryCard(cornerRadius: 24)
    }

    private var compressedVideoActionBar: some View {
        VStack(spacing: 10) {
            HStack {
                Text("\(accessibleCompressedVideoRecords.count.compactCountFormatted) compressed")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Spacer()
                Text("\(accessibleCompressedVideoRecords.reduce(0) { $0 + $1.storageSavedMB }.storageFormatted) Saved")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                    .contentTransition(.numericText())
            }

            Button {
                isShowingRecentlyDeletedGuide = true
            } label: {
                Label("Recently Deleted Instructions", systemImage: "photo.stack.fill")
                    .font(.headline.weight(.black))
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .foregroundStyle(AppPalette.ink)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 28, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(AppPalette.primaryText.opacity(0.20), lineWidth: 1) }
                    .shadow(color: AppPalette.acid.opacity(0.26), radius: 18, y: 10)
            }
            .buttonStyle(PremiumPressButtonStyle())
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(AppPalette.background.opacity(0.88))
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(AppPalette.brightStroke.opacity(0.32))
                .frame(height: 1)
        }
    }

    private var videoActionBar: some View {
        VStack(spacing: 10) {
            HStack {
                Text("\(selectedVideoIDs.count.compactCountFormatted) selected")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Spacer()
                Text("\(selectedVideoSavingsMB.storageFormatted) Can Be Saved")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                    .contentTransition(.numericText())
            }

            Button {
                gatePremium { prepareVideoCompressionPreview() }
            } label: {
                Label("Review Selected & Compress", systemImage: "video.fill")
                    .font(.headline.weight(.black))
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .foregroundStyle(AppPalette.ink)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 28, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(AppPalette.primaryText.opacity(0.20), lineWidth: 1) }
                    .shadow(color: AppPalette.acid.opacity(0.26), radius: 18, y: 10)
            }
            .buttonStyle(PremiumPressButtonStyle())
            .disabled(selectedVideoIDs.isEmpty || !viewModel.access.canRead)
            .opacity((selectedVideoIDs.isEmpty || !viewModel.access.canRead) ? 0.46 : 1)

            Button("Keep everything") {
                withAnimation(.snappy) {
                    selectedVideoIDs.removeAll()
                }
            }
            .font(.footnote.weight(.black))
            .foregroundStyle(AppPalette.acid)
            .frame(minHeight: 44)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(AppPalette.background.opacity(0.88))
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(AppPalette.brightStroke.opacity(0.32))
                .frame(height: 1)
        }
    }

    private var contactsSummaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Review before merging")
                        .font(.system(.title2, weight: .black).width(.compressed))
                        .foregroundStyle(AppPalette.primaryText)
                    Text(contactsSummarySubtitle)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineSpacing(2)
                }
                Spacer()
                Text("\(selectedContactGroupCount.compactCountFormatted) selected")
                    .font(.system(.headline, weight: .black).width(.condensed))
                    .foregroundStyle(AppPalette.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(AppPalette.actionGradient, in: .capsule)
                    .shadow(color: AppPalette.acid.opacity(0.24), radius: 12, y: 7)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 118), spacing: 10)], spacing: 10) {
                metric("Duplicate Groups Found", value: "\(cluster.contactsSummary.duplicateGroupCount.compactCountFormatted)")
                metric("Contacts Reviewed", value: "\(cluster.contactsSummary.contactsReviewed.compactCountFormatted)")
                metric("Recommended to Merge", value: "\(cluster.contactsSummary.recommendedMergeCount.compactCountFormatted)")
                metric("Duplicate Contacts", value: "\(cluster.itemCount.compactCountFormatted)")
                metric("Merge Actions Suggested", value: "\(cluster.contactsSummary.cleanupActionCount.compactCountFormatted)")
            }
        }
        .padding(18)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(AppPalette.acid.opacity(0.20))
                .frame(width: 160, height: 160)
                .blur(radius: 34)
                .offset(x: 62, y: -70)
        }
        .memoryCard(cornerRadius: 30)
    }

    private var contactGroupedResults: some View {
        LazyVStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Button("Deselect All") {
                    withAnimation(.snappy) {
                        selectedContactIDs.removeAll()
                    }
                }
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .premiumGlassControl(cornerRadius: 22)
                .buttonStyle(PremiumPressButtonStyle())

                Button("Select All") {
                    withAnimation(.snappy) {
                        selectedContactIDs = allContactMergeIDs
                    }
                }
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(AppPalette.actionGradient, in: .rect(cornerRadius: 22, style: .continuous))
                .shadow(color: AppPalette.acid.opacity(0.22), radius: 14, y: 8)
                .buttonStyle(PremiumPressButtonStyle())
            }

            ForEach(Array(sortedContactGroups.enumerated()), id: \.element.id) { index, group in
                ContactCleanupGroupView(
                    group: group,
                    selectedContactIDs: $selectedContactIDs,
                    onReviewMerge: { group in
                        activeContactMergePreview = ContactMergePreview.make(for: group, selectedContactIDs: Set(group.contacts.map(\.id)))
                    },
                    onDeleteContact: { contact in
                        pendingContactDelete = PendingContactDelete(contact: contact)
                        isShowingContactDeleteConfirmation = true
                    }
                )
                .contentReveal(delay: min(0.16, Double(index) * 0.018))
            }
        }
    }

    private var contactsPermissionCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "person.crop.circle.badge.exclamationmark")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 44, height: 44)
                .background(AppPalette.actionGradient, in: .circle)
                .shadow(color: AppPalette.acid.opacity(0.24), radius: 12, y: 7)

            VStack(alignment: .leading, spacing: 6) {
                Text("Contacts Access Needed")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Text("Memory Cleaner AI needs contacts access to find and merge duplicate contacts.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineSpacing(2)
                Button(viewModel.contactAccess == .notDetermined ? "Grant Access" : "Open Settings") {
                    handleContactsPermissionAction()
                }
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(minHeight: 44)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .memoryCard(cornerRadius: 26)
    }

    private var contactsEmptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "person.crop.circle.badge.checkmark")
                .font(.system(size: 42, weight: .black))
                .foregroundStyle(AppPalette.acid)
                .shadow(color: AppPalette.acid.opacity(0.48), radius: 18)
            Text("No Duplicate Contacts Found")
                .font(.system(.title3, weight: .black).width(.compressed))
                .foregroundStyle(AppPalette.primaryText)
            Text("Your contacts look organized. We did not find any duplicate contact groups to review.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
            Button("Scan Again") {
                viewModel.startScanFromUserAction()
            }
            .font(.headline.weight(.black))
            .foregroundStyle(AppPalette.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(AppPalette.actionGradient, in: .rect(cornerRadius: 27, style: .continuous))
            .shadow(color: AppPalette.acid.opacity(0.24), radius: 16, y: 9)
            .buttonStyle(PremiumPressButtonStyle())
        }
        .padding(22)
        .memoryCard(cornerRadius: 30)
    }

    private var contactsSafetyCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.shield.fill")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 44, height: 44)
                .background(AppPalette.actionGradient, in: .circle)
                .shadow(color: AppPalette.acid.opacity(0.22), radius: 12, y: 7)
            VStack(alignment: .leading, spacing: 3) {
                Text("Safe contacts cleanup")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Text("No contacts are selected automatically. Select a group, exclude any contact you do not want merged, or delete one bad duplicate after confirmation.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
            }
            Spacer()
        }
        .padding(16)
        .memoryCard(cornerRadius: 24)
    }

    private var contactsActionBar: some View {
        VStack(spacing: 10) {
            HStack {
                Text("\(selectedContactGroupCount.compactCountFormatted) groups selected")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Spacer()
                Text("\(selectedContactMergePreviews.count.compactCountFormatted) ready to merge")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                    .contentTransition(.numericText())
            }

            Button {
                gatePremium { activeBulkContactMergePreview = ContactBulkMergePreview(previews: selectedContactMergePreviews) }
            } label: {
                Label("Merge Selected", systemImage: "person.2.fill")
                    .font(.headline.weight(.black))
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .foregroundStyle(AppPalette.ink)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 28, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(AppPalette.primaryText.opacity(0.20), lineWidth: 1) }
                    .shadow(color: AppPalette.acid.opacity(0.26), radius: 18, y: 10)
            }
            .buttonStyle(PremiumPressButtonStyle())
            .disabled(selectedContactMergePreviews.isEmpty || !viewModel.contactAccess.canRead || isUpdatingContacts)
            .opacity((selectedContactMergePreviews.isEmpty || !viewModel.contactAccess.canRead || isUpdatingContacts) ? 0.46 : 1)

            Button("Deselect All") {
                withAnimation(.snappy) {
                    selectedContactIDs.removeAll()
                }
            }
            .font(.footnote.weight(.black))
            .foregroundStyle(AppPalette.acid)
            .frame(minHeight: 44)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(AppPalette.background.opacity(0.88))
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(AppPalette.brightStroke.opacity(0.32))
                .frame(height: 1)
        }
    }

    private var isContactsCluster: Bool {
        cluster.kind == .contacts
    }

    private var isVideoCluster: Bool {
        cluster.kind.isVideoReview
    }

    private var isCompressedVideoCluster: Bool {
        cluster.kind == .compressedVideos
    }

    private var navigationTitle: String {
        if isContactsCluster { return "Contacts Cleanup" }
        if isCompressedVideoCluster { return "Compressed by App" }
        if cluster.kind == .videos { return "Large Videos" }
        if cluster.kind == .screenRecordings { return "Screen Recordings" }
        if cluster.kind == .proResVideos { return "ProRes Videos" }
        if cluster.kind == .allVideos { return "All Videos" }
        if cluster.kind == .similar { return "Similar Photos" }
        if cluster.kind == .duplicates { return "Exact Duplicates" }
        if cluster.kind == .selfies { return "Selfies" }
        if cluster.kind == .livePhotos { return "Live Photos" }
        if cluster.kind == .bursts { return "Bursts" }
        if cluster.kind == .screenshots { return "Screenshot Pileup" }
        if cluster.kind == .animated { return "Animated" }
        if cluster.kind == .rawPhotos { return "RAW Photos" }
        if cluster.kind == .blurry { return "Blurry Photos" }
        return cluster.title
    }

    private var excludedMediaAssetIDs: Set<String> {
        deletedMediaAssetIDs.union(invalidMediaAssetIDs)
    }

    private var rawDisplayTiles: [PhotoTile] {
        let tiles = cluster.photoGroups.isEmpty ? cluster.tiles : cluster.photoGroups.flatMap(\.tiles)
        return tiles.filter { tile in
            guard let assetIdentifier = tile.assetIdentifier else { return false }
            return !excludedMediaAssetIDs.contains(assetIdentifier)
        }
    }

    private var displayTiles: [PhotoTile] {
        if cluster.kind.isManualPhotoReview || cluster.photoGroups.isEmpty {
            return sortedPhotoTiles(rawDisplayTiles)
        }
        return sortedPhotoGroups.flatMap(\.tiles)
    }

    private var activePhotoGroups: [CleanerPhotoGroup] {
        cluster.photoGroups.compactMap { group in
            let remainingTiles = group.tiles.filter { tile in
                guard let assetIdentifier = tile.assetIdentifier else { return false }
                return !excludedMediaAssetIDs.contains(assetIdentifier)
            }
            switch cluster.kind {
            case .duplicates, .similar:
                guard remainingTiles.count >= 2 else { return nil }
            default:
                guard !remainingTiles.isEmpty else { return nil }
            }
            let keeperID = cluster.kind.isManualPhotoReview ? "" : (remainingTiles.contains(where: { $0.id == group.recommendedKeeperID }) ? group.recommendedKeeperID : (remainingTiles.first(where: \.isKeeper)?.id ?? remainingTiles[0].id))
            return CleanerPhotoGroup(
                id: group.id,
                title: group.title,
                subtitle: group.subtitle,
                tiles: remainingTiles,
                recommendedKeeperID: keeperID,
                reclaimableMB: remainingTiles.filter { (cluster.kind.isManualPhotoReview || $0.id != keeperID) && !$0.isFavorite }.reduce(0) { $0 + $1.estimatedSizeMB },
                confidence: group.confidence
            )
        }
    }

    private var sortedPhotoGroups: [CleanerPhotoGroup] {
        sortedPhotoGroups(activePhotoGroups)
    }

    private var activeVideoGroups: [VideoCleanupGroup] {
        cluster.videoGroups.compactMap { group in
            let remainingVideos = group.videos.filter { !excludedMediaAssetIDs.contains($0.assetIdentifier) }
            guard !remainingVideos.isEmpty else { return nil }
            return VideoCleanupGroup(id: group.id, title: group.title, subtitle: group.subtitle, videos: remainingVideos, suggestedAction: group.suggestedAction, confidence: group.confidence)
        }
    }

    private var sortedVideoGroups: [VideoCleanupGroup] {
        sortedVideoGroups(activeVideoGroups)
    }

    private var activeContactGroups: [ContactCleanupGroup] {
        cluster.contactGroups.compactMap { group in
            let remainingContacts = group.contacts.filter { !removedContactIdentifiers.contains($0.contactIdentifier) }
            guard remainingContacts.count >= 2 else { return nil }
            return ContactCleanupGroup(
                id: group.id,
                title: "\(remainingContacts.count) Duplicate Contacts",
                subtitle: group.subtitle,
                contacts: remainingContacts,
                recommendedKeeperID: remainingContacts.first(where: \.isKeeper)?.contactIdentifier,
                suggestedAction: group.suggestedAction,
                confidence: group.confidence,
                matchReason: group.matchReason
            )
        }
    }

    private var sortedContactGroups: [ContactCleanupGroup] {
        sortedContactGroups(activeContactGroups)
    }

    private var displayTileCount: Int {
        displayTiles.count
    }

    private var reviewedPhotoCount: Int {
        cluster.photoGroups.isEmpty ? cluster.itemCount : displayTiles.count
    }

    private var recommendedKeepCount: Int {
        let groupKeepCount = activePhotoGroups.reduce(0) { $0 + $1.recommendedKeepCount }
        if groupKeepCount > 0 { return groupKeepCount }
        if cluster.kind.isManualPhotoReview || cluster.kind == .blurry {
            return displayTiles.filter(\.isFavorite).count
        }
        return displayTiles.filter(\.isKeeper).count
    }

    private var selectedStorageMB: Int {
        displayTiles
            .filter { selectedTileIDs.contains($0.id) }
            .reduce(0) { partialResult, tile in partialResult + tile.estimatedSizeMB }
    }

    private var recommendedDeletionIDs: Set<String> {
        var ids = Set<String>()
        if activePhotoGroups.isEmpty {
            ids.formUnion(displayTiles.filter { !$0.isKeeper && !$0.isFavorite }.map(\.id))
        } else {
            for group in activePhotoGroups {
                let keepID = effectiveKeeperID(for: group)
                ids.formUnion(group.tiles.filter { tile in
                    tile.id != keepID && !tile.isFavorite && !userKeptPhotoIDs.contains(tile.id)
                }.map(\.id))
            }
        }
        return ids
    }

    private var userKeptTileIDs: Set<String> {
        var kept = userKeptPhotoIDs
        for group in activePhotoGroups {
            if let keepID = effectiveKeeperID(for: group) {
                kept.insert(keepID)
            }
        }
        if activePhotoGroups.isEmpty {
            kept.formUnion(displayTiles.filter { $0.isKeeper || $0.isFavorite }.map(\.id))
        } else {
            kept.formUnion(displayTiles.filter(\.isFavorite).map(\.id))
        }
        return kept
    }

    private var hasNoRealResults: Bool {
        cluster.kind.isPhotoReview && activePhotoGroups.isEmpty
    }

    private var allVideos: [VideoCleanupItem] {
        sortedVideoGroups.flatMap(\.videos)
    }

    private var uniqueVideos: [VideoCleanupItem] {
        var seen = Set<String>()
        var output: [VideoCleanupItem] = []
        for video in allVideos where !seen.contains(video.id) {
            seen.insert(video.id)
            output.append(video)
        }
        return output
    }

    private var recommendedVideoIDs: Set<String> {
        Set<String>()
    }

    private var selectedVideos: [VideoCleanupItem] {
        uniqueVideos.filter { selectedVideoIDs.contains($0.id) }
    }

    private var compressedOriginalVideoIDs: Set<String> {
        Set(viewModel.compressedVideoRecords.map(\.originalAssetIdentifier))
    }

    private var accessibleCompressedVideoRecords: [CompressedVideoRecord] {
        viewModel.accessibleCompressedVideoRecords
    }

    private var selectedOriginalVideoMB: Int {
        selectedVideos.reduce(0) { $0 + $1.originalSizeMB }
    }

    private var selectedCompressedVideoMB: Int {
        selectedVideos.reduce(0) { partialResult, video in
            partialResult + compressedSizeMB(for: video)
        }
    }

    private var selectedVideoSavingsMB: Int {
        max(0, selectedOriginalVideoMB - selectedCompressedVideoMB)
    }

    private var selectedVideoReduction: Double {
        selectedOriginalVideoMB > 0 ? Double(selectedVideoSavingsMB) / Double(selectedOriginalVideoMB) : 0
    }

    private var recommendedContactCleanupIDs: Set<String> {
        allContactMergeIDs
    }

    private var allContactMergeIDs: Set<String> {
        Set(sortedContactGroups.flatMap { group in group.contacts.map(\.id) })
    }

    private var selectedContactGroupCount: Int {
        selectedContactMergePreviews.count
    }

    private var selectedContactMergePreviews: [ContactMergePreview] {
        sortedContactGroups.compactMap { group in
            let selectedInGroup = selectedContactIDs.intersection(Set(group.contacts.map(\.id)))
            guard selectedInGroup.count >= 2 else { return nil }
            return ContactMergePreview.make(for: group, selectedContactIDs: selectedContactIDs)
        }
    }

    private var contactsSummarySubtitle: String {
        if !viewModel.contactAccess.canRead { return viewModel.contactAccess.displayMessage }
        if cluster.contactGroups.isEmpty { return cluster.subtitle }
        return "\(cluster.contactGroups.count) duplicate groups found. Choose the groups you want to merge. Nothing merges or deletes automatically."
    }

    private var summarySubtitle: String {
        if hasNoRealResults { return cluster.subtitle }
        if cluster.photoGroups.isEmpty { return cluster.subtitle }
        switch cluster.kind {
        case .duplicates:
            return "\(cluster.photoGroups.count) exact duplicate groups found. Originals are protected and exact copies are selected. Deleted items move to Apple Photos Recently Deleted."
        case .selfies:
            return "\(cluster.photoGroups.count) selfie sections found. Nothing is deleted automatically — choose the selfies you no longer want."
        case .livePhotos:
            return "\(cluster.photoGroups.count) Live Photo sections found. Review each item manually before moving anything to Recently Deleted."
        case .bursts:
            return "\(cluster.photoGroups.count) burst sections found. Pick only the burst frames you want to remove."
        case .screenshots:
            return "\(cluster.photoGroups.count) screenshot sections found. Old captures are selected for review and confirmed before moving to Recently Deleted."
        case .animated:
            return "\(cluster.photoGroups.count) animated image sections found. Manually choose what to delete."
        case .rawPhotos:
            return "\(cluster.photoGroups.count) RAW photo sections found. Review large originals before deleting."
        case .blurry:
            return "\(cluster.photoGroups.count) blur quality sections found. Favorites stay protected and selected items require confirmation."
        default:
            return "\(cluster.photoGroups.count) groups found. Best results are protected and selected items require confirmation before moving to Recently Deleted."
        }
    }

    private var photoGroupMetricTitle: String {
        switch cluster.kind {
        case .duplicates:
            "Exact Duplicate Groups"
        case .selfies:
            "Selfie Sections"
        case .livePhotos:
            "Live Photo Sections"
        case .bursts:
            "Burst Sections"
        case .screenshots:
            "Screenshot Sections"
        case .animated:
            "Animated Sections"
        case .rawPhotos:
            "RAW Sections"
        case .blurry:
            "Blur Sections"
        default:
            "Similar Groups Found"
        }
    }

    private var photoReviewedMetricTitle: String {
        switch cluster.kind {
        case .selfies:
            "Selfies Reviewed"
        case .livePhotos:
            "Live Photos Reviewed"
        case .bursts:
            "Burst Photos Reviewed"
        case .screenshots:
            "Screenshots Reviewed"
        case .animated:
            "Animated Reviewed"
        case .rawPhotos:
            "RAW Photos Reviewed"
        case .blurry:
            "Blurry Photos Reviewed"
        default:
            "Photos Reviewed"
        }
    }

    private var photoKeepMetricTitle: String {
        switch cluster.kind {
        case .selfies, .livePhotos, .bursts, .screenshots, .animated, .rawPhotos, .blurry:
            "Favorites Protected"
        default:
            "Recommended to Keep"
        }
    }

    private var photoEmptyTitle: String {
        switch cluster.kind {
        case .duplicates:
            "No Exact Duplicates Found"
        case .selfies:
            "No Selfies Found"
        case .livePhotos:
            "No Live Photos Found"
        case .bursts:
            "No Bursts Found"
        case .screenshots:
            "No Screenshot Pileup Found"
        case .animated:
            "No Animated Images Found"
        case .rawPhotos:
            "No RAW Photos Found"
        case .blurry:
            "No Blurry Photos Found"
        default:
            "No Similar Photos Found"
        }
    }

    private var photoEmptyMessage: String {
        switch cluster.kind {
        case .duplicates:
            "We did not find any valid duplicate photo groups available on this device."
        case .selfies:
            "We did not find accessible selfies available on this device to review."
        case .livePhotos:
            "We did not find accessible Live Photos available on this device to review."
        case .bursts:
            "We did not find accessible burst photos available on this device to review."
        case .screenshots:
            "We did not find accessible screenshots, receipts, or confirmations to clean up."
        case .animated:
            "We did not find accessible animated images available on this device to review."
        case .rawPhotos:
            "We did not find accessible RAW photos available on this device to review."
        case .blurry:
            "We did not find accessible low-focus images available on this device to review."
        default:
            "We did not find any valid similar photo groups available on this device."
        }
    }

    private var videoSummarySubtitle: String {
        if !viewModel.access.canRead { return viewModel.access.displayMessage }
        if cluster.videoGroups.isEmpty { return cluster.subtitle }
        if cluster.kind == .allVideos {
            return "\(cluster.videoGroups.count) video sections found. Nothing is selected automatically. Scroll, tap Review, and choose only the videos you want to compress."
        }
        return "\(cluster.videoGroups.count) sections found. Nothing is selected automatically. Review each video, check the estimated compression time, then choose what to compress."
    }

    private var sortControl: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Review Order")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.secondaryText)
                Text(activeSort.title(for: cluster.kind))
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }

            Spacer(minLength: 10)

            Button {
                isShowingSortSheet = true
            } label: {
                Label("Sort: \(activeSort.shortTitle(for: cluster.kind))", systemImage: "arrow.up.arrow.down")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.ink)
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .frame(height: 44)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 22, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(AppPalette.primaryText.opacity(0.18), lineWidth: 1) }
                    .shadow(color: AppPalette.acid.opacity(0.22), radius: 12, y: 7)
            }
            .buttonStyle(PremiumPressButtonStyle())
            .accessibilityLabel("Sort review results")
        }
        .padding(14)
        .memoryCard(cornerRadius: 24)
    }

    private var activeSort: ReviewSortOption {
        let availableOptions = ReviewSortOption.options(for: cluster.kind)
        return availableOptions.contains(activeSortOption) ? activeSortOption : .appRecommendations
    }

    private func metric(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.system(.headline, weight: .black).width(.condensed))
                .foregroundStyle(AppPalette.primaryText)
                .contentTransition(.numericText())
            Text(title)
                .font(.caption2.weight(.black))
                .foregroundStyle(AppPalette.mutedText)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .premiumGlassControl(cornerRadius: 17)
    }

    private func sortedPhotoGroups(_ groups: [CleanerPhotoGroup]) -> [CleanerPhotoGroup] {
        groups
            .map { group in
                CleanerPhotoGroup(
                    id: group.id,
                    title: group.title,
                    subtitle: group.subtitle,
                    tiles: sortedPhotoTiles(group.tiles),
                    recommendedKeeperID: group.recommendedKeeperID,
                    reclaimableMB: group.reclaimableMB,
                    confidence: group.confidence
                )
            }
            .sorted { lhs, rhs in
                comparePhotoGroups(lhs, rhs, using: activeSort)
            }
    }

    private func sortedPhotoTiles(_ tiles: [PhotoTile]) -> [PhotoTile] {
        tiles.sorted { lhs, rhs in
            comparePhotoTiles(lhs, rhs, using: activeSort)
        }
    }

    private func sortedVideoGroups(_ groups: [VideoCleanupGroup]) -> [VideoCleanupGroup] {
        if activeSort == .appRecommendations {
            return groups
                .map { group in
                    VideoCleanupGroup(
                        id: group.id,
                        title: group.title,
                        subtitle: group.subtitle,
                        videos: sortedVideos(group.videos),
                        suggestedAction: group.suggestedAction,
                        confidence: group.confidence
                    )
                }
                .sorted { lhs, rhs in
                    compareVideoGroups(lhs, rhs, using: activeSort)
                }
        }

        return globallySortedVideoGroups(from: groups)
    }

    private func sortedVideos(_ videos: [VideoCleanupItem]) -> [VideoCleanupItem] {
        videos.sorted { lhs, rhs in
            compareVideos(lhs, rhs, using: activeSort)
        }
    }

    private func globallySortedVideoGroups(from groups: [VideoCleanupGroup]) -> [VideoCleanupGroup] {
        let sortedUniqueVideos = sortedVideos(uniqueVideoItems(groups.flatMap(\.videos)))
        guard !sortedUniqueVideos.isEmpty else { return [] }

        let chunkSize = 60
        return stride(from: 0, to: sortedUniqueVideos.count, by: chunkSize).map { startIndex in
            let endIndex = min(startIndex + chunkSize, sortedUniqueVideos.count)
            let videos = Array(sortedUniqueVideos[startIndex..<endIndex])
            let rangeText = sortedUniqueVideos.count > chunkSize ? " • Videos \(startIndex + 1)-\(endIndex)" : ""
            return VideoCleanupGroup(
                id: "\(cluster.id)-sorted-\(activeSort.rawValue)-\(startIndex / chunkSize)",
                title: sortedUniqueVideos.count > chunkSize ? "\(navigationTitle) \((startIndex / chunkSize) + 1)" : navigationTitle,
                subtitle: "Sorted by \(activeSort.title(for: cluster.kind))\(rangeText)",
                videos: videos,
                suggestedAction: "Manual Review",
                confidence: groups.map(\.confidence).max() ?? cluster.confidence
            )
        }
    }

    private func uniqueVideoItems(_ videos: [VideoCleanupItem]) -> [VideoCleanupItem] {
        var seenIDs = Set<String>()
        var output: [VideoCleanupItem] = []
        for video in videos where !seenIDs.contains(video.id) {
            seenIDs.insert(video.id)
            output.append(video)
        }
        return output
    }

    private func sortedContactGroups(_ groups: [ContactCleanupGroup]) -> [ContactCleanupGroup] {
        groups
            .map { group in
                ContactCleanupGroup(
                    id: group.id,
                    title: group.title,
                    subtitle: group.subtitle,
                    contacts: sortedContacts(group.contacts),
                    recommendedKeeperID: group.recommendedKeeperID,
                    suggestedAction: group.suggestedAction,
                    confidence: group.confidence,
                    matchReason: group.matchReason
                )
            }
            .sorted { lhs, rhs in
                compareContactGroups(lhs, rhs, using: activeSort)
            }
    }

    private func sortedContacts(_ contacts: [ContactCleanupItem]) -> [ContactCleanupItem] {
        contacts.sorted { lhs, rhs in
            if lhs.isKeeper != rhs.isKeeper { return lhs.isKeeper && !rhs.isKeeper }
            return lhs.qualityScore > rhs.qualityScore
        }
    }

    private func comparePhotoGroups(_ lhs: CleanerPhotoGroup, _ rhs: CleanerPhotoGroup, using option: ReviewSortOption) -> Bool {
        switch option {
        case .dateNewest:
            return newestPhotoDate(in: lhs) > newestPhotoDate(in: rhs)
        case .dateOldest:
            return oldestPhotoDate(in: lhs) < oldestPhotoDate(in: rhs)
        case .sizeLargest:
            return lhs.reclaimableMB == rhs.reclaimableMB ? lhs.tiles.count > rhs.tiles.count : lhs.reclaimableMB > rhs.reclaimableMB
        case .sizeSmallest:
            return lhs.reclaimableMB == rhs.reclaimableMB ? lhs.tiles.count < rhs.tiles.count : lhs.reclaimableMB < rhs.reclaimableMB
        case .location:
            let lhsLocation = locationSortKey(for: lhs)
            let rhsLocation = locationSortKey(for: rhs)
            return lhsLocation == rhsLocation ? lhs.reclaimableMB > rhs.reclaimableMB : lhsLocation.localizedStandardCompare(rhsLocation) == .orderedAscending
        case .selectedFirst:
            return selectedPhotoCount(lhs) == selectedPhotoCount(rhs) ? lhs.reclaimableMB > rhs.reclaimableMB : selectedPhotoCount(lhs) > selectedPhotoCount(rhs)
        case .keepRecommendationsFirst:
            return lhs.recommendedKeepCount == rhs.recommendedKeepCount ? lhs.confidence > rhs.confidence : lhs.recommendedKeepCount > rhs.recommendedKeepCount
        case .favoritesFirst:
            return favoritePhotoCount(lhs) == favoritePhotoCount(rhs) ? lhs.confidence > rhs.confidence : favoritePhotoCount(lhs) > favoritePhotoCount(rhs)
        case .confidenceHighest, .extremelyHighConfidenceFirst:
            return lhs.confidence == rhs.confidence ? lhs.reclaimableMB > rhs.reclaimableMB : lhs.confidence > rhs.confidence
        case .largestGroupsFirst:
            return lhs.tiles.count == rhs.tiles.count ? lhs.reclaimableMB > rhs.reclaimableMB : lhs.tiles.count > rhs.tiles.count
        case .largestSavingsFirst:
            return lhs.reclaimableMB == rhs.reclaimableMB ? lhs.confidence > rhs.confidence : lhs.reclaimableMB > rhs.reclaimableMB
        case .category:
            return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
        case .oldCapturesFirst:
            return screenshotPriority(lhs, preferred: "Old Capture") == screenshotPriority(rhs, preferred: "Old Capture") ? lhs.reclaimableMB > rhs.reclaimableMB : screenshotPriority(lhs, preferred: "Old Capture") > screenshotPriority(rhs, preferred: "Old Capture")
        case .receiptsFirst:
            return screenshotPriority(lhs, preferred: "Receipt") == screenshotPriority(rhs, preferred: "Receipt") ? lhs.reclaimableMB > rhs.reclaimableMB : screenshotPriority(lhs, preferred: "Receipt") > screenshotPriority(rhs, preferred: "Receipt")
        case .confirmationsFirst:
            return screenshotPriority(lhs, preferred: "Confirmation") == screenshotPriority(rhs, preferred: "Confirmation") ? lhs.reclaimableMB > rhs.reclaimableMB : screenshotPriority(lhs, preferred: "Confirmation") > screenshotPriority(rhs, preferred: "Confirmation")
        case .blurWorstFirst, .focusLowestFirst:
            return blurPriority(lhs) == blurPriority(rhs) ? lhs.reclaimableMB > rhs.reclaimableMB : blurPriority(lhs) > blurPriority(rhs)
        default:
            return photoRecommendationScore(lhs) == photoRecommendationScore(rhs) ? lhs.reclaimableMB > rhs.reclaimableMB : photoRecommendationScore(lhs) > photoRecommendationScore(rhs)
        }
    }

    private func comparePhotoTiles(_ lhs: PhotoTile, _ rhs: PhotoTile, using option: ReviewSortOption) -> Bool {
        switch option {
        case .dateNewest:
            let lhsDate = validCreationTime(lhs.creationTime) ?? -Double.greatestFiniteMagnitude
            let rhsDate = validCreationTime(rhs.creationTime) ?? -Double.greatestFiniteMagnitude
            return lhsDate == rhsDate ? lhs.id.localizedStandardCompare(rhs.id) == .orderedAscending : lhsDate > rhsDate
        case .dateOldest:
            let lhsDate = validCreationTime(lhs.creationTime) ?? Double.greatestFiniteMagnitude
            let rhsDate = validCreationTime(rhs.creationTime) ?? Double.greatestFiniteMagnitude
            return lhsDate == rhsDate ? lhs.id.localizedStandardCompare(rhs.id) == .orderedAscending : lhsDate < rhsDate
        case .sizeLargest:
            return lhs.estimatedSizeMB == rhs.estimatedSizeMB ? comparePhotoTiles(lhs, rhs, using: .dateNewest) : lhs.estimatedSizeMB > rhs.estimatedSizeMB
        case .sizeSmallest:
            return lhs.estimatedSizeMB == rhs.estimatedSizeMB ? comparePhotoTiles(lhs, rhs, using: .dateOldest) : lhs.estimatedSizeMB < rhs.estimatedSizeMB
        case .location:
            let lhsLocation = locationSortKey(for: lhs)
            let rhsLocation = locationSortKey(for: rhs)
            return lhsLocation == rhsLocation ? lhs.creationTime > rhs.creationTime : lhsLocation.localizedStandardCompare(rhsLocation) == .orderedAscending
        case .selectedFirst:
            return selectedTileIDs.contains(lhs.id) == selectedTileIDs.contains(rhs.id) ? lhs.estimatedSizeMB > rhs.estimatedSizeMB : selectedTileIDs.contains(lhs.id) && !selectedTileIDs.contains(rhs.id)
        case .keepRecommendationsFirst:
            return lhs.isKeeper == rhs.isKeeper ? lhs.qualityScore > rhs.qualityScore : lhs.isKeeper && !rhs.isKeeper
        case .favoritesFirst:
            return lhs.isFavorite == rhs.isFavorite ? lhs.qualityScore > rhs.qualityScore : lhs.isFavorite && !rhs.isFavorite
        case .confidenceHighest, .extremelyHighConfidenceFirst:
            return confidenceRank(lhs) == confidenceRank(rhs) ? lhs.qualityScore > rhs.qualityScore : confidenceRank(lhs) > confidenceRank(rhs)
        case .largestGroupsFirst, .largestSavingsFirst:
            return lhs.estimatedSizeMB == rhs.estimatedSizeMB ? lhs.qualityScore < rhs.qualityScore : lhs.estimatedSizeMB > rhs.estimatedSizeMB
        case .category:
            return (lhs.primaryBadge ?? "Other").localizedStandardCompare(rhs.primaryBadge ?? "Other") == .orderedAscending
        case .oldCapturesFirst:
            return tileBadgePriority(lhs, preferred: "Old Capture") == tileBadgePriority(rhs, preferred: "Old Capture") ? lhs.creationTime < rhs.creationTime : tileBadgePriority(lhs, preferred: "Old Capture") > tileBadgePriority(rhs, preferred: "Old Capture")
        case .receiptsFirst:
            return tileBadgePriority(lhs, preferred: "Receipt") == tileBadgePriority(rhs, preferred: "Receipt") ? lhs.creationTime < rhs.creationTime : tileBadgePriority(lhs, preferred: "Receipt") > tileBadgePriority(rhs, preferred: "Receipt")
        case .confirmationsFirst:
            return tileBadgePriority(lhs, preferred: "Confirmation") == tileBadgePriority(rhs, preferred: "Confirmation") ? lhs.creationTime < rhs.creationTime : tileBadgePriority(lhs, preferred: "Confirmation") > tileBadgePriority(rhs, preferred: "Confirmation")
        case .blurWorstFirst, .focusLowestFirst:
            return blurPriority(lhs) == blurPriority(rhs) ? lhs.estimatedSizeMB > rhs.estimatedSizeMB : blurPriority(lhs) > blurPriority(rhs)
        default:
            return photoTileRecommendationScore(lhs) == photoTileRecommendationScore(rhs) ? lhs.estimatedSizeMB > rhs.estimatedSizeMB : photoTileRecommendationScore(lhs) > photoTileRecommendationScore(rhs)
        }
    }

    private func compareVideoGroups(_ lhs: VideoCleanupGroup, _ rhs: VideoCleanupGroup, using option: ReviewSortOption) -> Bool {
        switch option {
        case .dateNewest:
            return newestVideoDate(in: lhs) > newestVideoDate(in: rhs)
        case .dateOldest:
            return oldestVideoDate(in: lhs) < oldestVideoDate(in: rhs)
        case .sizeLargest:
            return videoOriginalSize(lhs) > videoOriginalSize(rhs)
        case .sizeSmallest:
            return videoOriginalSize(lhs) < videoOriginalSize(rhs)
        case .durationLongest:
            return maxVideoDuration(lhs) > maxVideoDuration(rhs)
        case .durationShortest:
            return minVideoDuration(lhs) < minVideoDuration(rhs)
        case .location:
            let lhsLocation = locationSortKey(for: lhs)
            let rhsLocation = locationSortKey(for: rhs)
            return lhsLocation == rhsLocation ? videoOriginalSize(lhs) > videoOriginalSize(rhs) : lhsLocation.localizedStandardCompare(rhsLocation) == .orderedAscending
        case .resolution:
            return maxVideoResolution(lhs) == maxVideoResolution(rhs) ? videoOriginalSize(lhs) > videoOriginalSize(rhs) : maxVideoResolution(lhs) > maxVideoResolution(rhs)
        case .compressionSavingsHighest:
            return videoSavings(lhs) > videoSavings(rhs)
        case .selectedFirst:
            return selectedVideoCount(lhs) == selectedVideoCount(rhs) ? videoSavings(lhs) > videoSavings(rhs) : selectedVideoCount(lhs) > selectedVideoCount(rhs)
        case .screenRecordingsFirst:
            return screenRecordingCount(lhs) == screenRecordingCount(rhs) ? videoSavings(lhs) > videoSavings(rhs) : screenRecordingCount(lhs) > screenRecordingCount(rhs)
        case .confidenceHighest:
            return lhs.confidence == rhs.confidence ? videoSavings(lhs) > videoSavings(rhs) : lhs.confidence > rhs.confidence
        default:
            return videoRecommendationScore(lhs) == videoRecommendationScore(rhs) ? videoSavings(lhs) > videoSavings(rhs) : videoRecommendationScore(lhs) > videoRecommendationScore(rhs)
        }
    }

    private func compareVideos(_ lhs: VideoCleanupItem, _ rhs: VideoCleanupItem, using option: ReviewSortOption) -> Bool {
        switch option {
        case .dateNewest:
            let lhsDate = validCreationTime(lhs.creationTime) ?? -Double.greatestFiniteMagnitude
            let rhsDate = validCreationTime(rhs.creationTime) ?? -Double.greatestFiniteMagnitude
            return lhsDate == rhsDate ? lhs.id.localizedStandardCompare(rhs.id) == .orderedAscending : lhsDate > rhsDate
        case .dateOldest:
            let lhsDate = validCreationTime(lhs.creationTime) ?? Double.greatestFiniteMagnitude
            let rhsDate = validCreationTime(rhs.creationTime) ?? Double.greatestFiniteMagnitude
            return lhsDate == rhsDate ? lhs.id.localizedStandardCompare(rhs.id) == .orderedAscending : lhsDate < rhsDate
        case .sizeLargest:
            return lhs.originalSizeMB == rhs.originalSizeMB ? compareVideos(lhs, rhs, using: .dateNewest) : lhs.originalSizeMB > rhs.originalSizeMB
        case .sizeSmallest:
            return lhs.originalSizeMB == rhs.originalSizeMB ? compareVideos(lhs, rhs, using: .dateOldest) : lhs.originalSizeMB < rhs.originalSizeMB
        case .durationLongest:
            return lhs.durationSeconds == rhs.durationSeconds ? compareVideos(lhs, rhs, using: .dateNewest) : lhs.durationSeconds > rhs.durationSeconds
        case .durationShortest:
            return lhs.durationSeconds == rhs.durationSeconds ? compareVideos(lhs, rhs, using: .dateOldest) : lhs.durationSeconds < rhs.durationSeconds
        case .location:
            let lhsLocation = locationSortKey(for: lhs)
            let rhsLocation = locationSortKey(for: rhs)
            return lhsLocation == rhsLocation ? lhs.creationTime > rhs.creationTime : lhsLocation.localizedStandardCompare(rhsLocation) == .orderedAscending
        case .resolution:
            return lhs.resolutionSortRank == rhs.resolutionSortRank ? lhs.originalSizeMB > rhs.originalSizeMB : lhs.resolutionSortRank > rhs.resolutionSortRank
        case .compressionSavingsHighest:
            return lhs.balancedSavingsMB > rhs.balancedSavingsMB
        case .selectedFirst:
            return selectedVideoIDs.contains(lhs.id) == selectedVideoIDs.contains(rhs.id) ? lhs.balancedSavingsMB > rhs.balancedSavingsMB : selectedVideoIDs.contains(lhs.id) && !selectedVideoIDs.contains(rhs.id)
        case .screenRecordingsFirst:
            let lhsIsRecording = lhs.badges.contains("Screen Recording")
            let rhsIsRecording = rhs.badges.contains("Screen Recording")
            return lhsIsRecording == rhsIsRecording ? lhs.balancedSavingsMB > rhs.balancedSavingsMB : lhsIsRecording && !rhsIsRecording
        default:
            return videoItemRecommendationScore(lhs) == videoItemRecommendationScore(rhs) ? lhs.balancedSavingsMB > rhs.balancedSavingsMB : videoItemRecommendationScore(lhs) > videoItemRecommendationScore(rhs)
        }
    }

    private func compareContactGroups(_ lhs: ContactCleanupGroup, _ rhs: ContactCleanupGroup, using option: ReviewSortOption) -> Bool {
        switch option {
        case .confidenceHighest:
            return lhs.confidence == rhs.confidence ? lhs.contacts.count > rhs.contacts.count : lhs.confidence > rhs.confidence
        case .nameAZ:
            return primaryContactName(lhs).localizedStandardCompare(primaryContactName(rhs)) == .orderedAscending
        case .nameZA:
            return primaryContactName(lhs).localizedStandardCompare(primaryContactName(rhs)) == .orderedDescending
        case .duplicatesMost:
            return lhs.contacts.count == rhs.contacts.count ? lhs.confidence > rhs.confidence : lhs.contacts.count > rhs.contacts.count
        case .mostCompleteFirst:
            return contactCompletenessScore(lhs) == contactCompletenessScore(rhs) ? lhs.confidence > rhs.confidence : contactCompletenessScore(lhs) > contactCompletenessScore(rhs)
        case .missingInformationFirst, .needsReview:
            return missingContactInfoScore(lhs) == missingContactInfoScore(rhs) ? lhs.confidence < rhs.confidence : missingContactInfoScore(lhs) > missingContactInfoScore(rhs)
        case .samePhoneNumber:
            return contactMatchReasonScore(lhs, contains: "Number") == contactMatchReasonScore(rhs, contains: "Number") ? lhs.confidence > rhs.confidence : contactMatchReasonScore(lhs, contains: "Number") > contactMatchReasonScore(rhs, contains: "Number")
        case .sameEmailAddress:
            return contactMatchReasonScore(lhs, contains: "Email") == contactMatchReasonScore(rhs, contains: "Email") ? lhs.confidence > rhs.confidence : contactMatchReasonScore(lhs, contains: "Email") > contactMatchReasonScore(rhs, contains: "Email")
        case .sourceAccount:
            return contactSourceScore(lhs) == contactSourceScore(rhs) ? primaryContactName(lhs).localizedStandardCompare(primaryContactName(rhs)) == .orderedAscending : contactSourceScore(lhs) > contactSourceScore(rhs)
        case .selectedFirst:
            return selectedContactCount(lhs) == selectedContactCount(rhs) ? lhs.confidence > rhs.confidence : selectedContactCount(lhs) > selectedContactCount(rhs)
        default:
            return contactRecommendationScore(lhs) == contactRecommendationScore(rhs) ? lhs.contacts.count > rhs.contacts.count : contactRecommendationScore(lhs) > contactRecommendationScore(rhs)
        }
    }

    private func photoRecommendationScore(_ group: CleanerPhotoGroup) -> Double {
        let protectedPenalty = Double(favoritePhotoCount(group)) * 0.08
        let categoryBoost: Double
        switch cluster.kind {
        case .duplicates:
            categoryBoost = group.confidence * 1200 + Double(group.tiles.count * 28)
        case .similar:
            categoryBoost = group.confidence * 1300 + Double(group.tiles.count * 20)
        case .screenshots:
            categoryBoost = Double(screenshotPriority(group, preferred: "Old Capture") * 160) + group.confidence * 900
        case .blurry:
            categoryBoost = Double(blurPriority(group) * 150) + group.confidence * 900
        default:
            categoryBoost = group.confidence * 1000
        }
        return categoryBoost + Double(group.reclaimableMB) + Double(group.selectedDeletionCount * 22) - protectedPenalty
    }

    private func photoTileRecommendationScore(_ tile: PhotoTile) -> Double {
        let selectedBoost = selectedTileIDs.contains(tile.id) ? 180.0 : 0.0
        let keepPenalty = tile.isKeeper || tile.isFavorite ? -240.0 : 0.0
        let lowQualityBoost = tile.isLowerQuality ? 120.0 : 0.0
        let confidenceBoost = Double(confidenceRank(tile) * 70)
        let blurBoost = cluster.kind == .blurry ? Double(blurPriority(tile) * 42) : 0.0
        return Double(tile.qualityScore) + Double(tile.estimatedSizeMB) + selectedBoost + lowQualityBoost + confidenceBoost + blurBoost + keepPenalty
    }

    private func videoRecommendationScore(_ group: VideoCleanupGroup) -> Double {
        group.confidence * 1000 + Double(videoSavings(group)) + Double(group.selectedCleanupCount * 26) - Double(group.videos.filter(\.isProtected).count * 40)
    }

    private func videoItemRecommendationScore(_ video: VideoCleanupItem) -> Double {
        let protectedPenalty = video.isProtected ? -320.0 : 0.0
        let recordingBoost = video.badges.contains("Screen Recording") ? 100.0 : 0.0
        return Double(video.balancedSavingsMB) + recordingBoost + protectedPenalty
    }

    private func contactRecommendationScore(_ group: ContactCleanupGroup) -> Double {
        group.confidence * 1000 + Double(group.contacts.count * 45) + Double(contactCompletenessScore(group))
    }

    private func newestPhotoDate(in group: CleanerPhotoGroup) -> TimeInterval { group.tiles.compactMap { validCreationTime($0.creationTime) }.max() ?? -Double.greatestFiniteMagnitude }
    private func oldestPhotoDate(in group: CleanerPhotoGroup) -> TimeInterval { group.tiles.compactMap { validCreationTime($0.creationTime) }.min() ?? Double.greatestFiniteMagnitude }
    private func selectedPhotoCount(_ group: CleanerPhotoGroup) -> Int { group.tiles.filter { selectedTileIDs.contains($0.id) }.count }
    private func favoritePhotoCount(_ group: CleanerPhotoGroup) -> Int { group.tiles.filter(\.isFavorite).count }
    private func locationScore(_ tiles: [PhotoTile]) -> Int { tiles.filter(\.hasLocation).count }
    private func locationSortKey(for group: CleanerPhotoGroup) -> String {
        group.tiles.map(locationSortKey(for:)).min() ?? "~Location Not Available"
    }
    private func locationSortKey(for tile: PhotoTile) -> String {
        guard tile.hasLocation else { return "~Location Not Available" }
        if let readableLocation = MediaLocationService.cachedLocation(latitude: tile.locationLatitude, longitude: tile.locationLongitude) {
            return readableLocation.sortKey
        }
        return "Location Loading"
    }
    private func confidenceRank(_ tile: PhotoTile) -> Int {
        switch tile.confidenceLabel {
        case "Extremely High Confidence Match": 4
        case "High Confidence Match": 3
        case "Medium Confidence Match": 2
        case "Needs Review": 1
        default: tile.qualityScore / 25
        }
    }
    private func screenshotPriority(_ group: CleanerPhotoGroup, preferred: String) -> Int {
        group.tiles.map { tileBadgePriority($0, preferred: preferred) }.max() ?? 0
    }
    private func tileBadgePriority(_ tile: PhotoTile, preferred: String) -> Int {
        let badge = tile.primaryBadge ?? "Other"
        if badge.localizedCaseInsensitiveContains(preferred) { return 4 }
        if preferred == "Confirmation" && (badge.localizedCaseInsensitiveContains("Confirmation") || badge.localizedCaseInsensitiveContains("Payment") || badge.localizedCaseInsensitiveContains("Booking")) { return 4 }
        if badge.localizedCaseInsensitiveContains("Old Capture") { return 3 }
        if badge.localizedCaseInsensitiveContains("Screenshot") { return 2 }
        return 1
    }
    private func blurPriority(_ group: CleanerPhotoGroup) -> Int {
        group.tiles.map(blurPriority).max() ?? 0
    }
    private func blurPriority(_ tile: PhotoTile) -> Int {
        switch tile.primaryBadge {
        case "Blurry": 4
        case "Low Focus": 3
        case "Poor Sharpness": 2
        default: tile.isLowerQuality ? 1 : 0
        }
    }
    private func newestVideoDate(in group: VideoCleanupGroup) -> TimeInterval { group.videos.compactMap { validCreationTime($0.creationTime) }.max() ?? -Double.greatestFiniteMagnitude }
    private func oldestVideoDate(in group: VideoCleanupGroup) -> TimeInterval { group.videos.compactMap { validCreationTime($0.creationTime) }.min() ?? Double.greatestFiniteMagnitude }
    private func videoOriginalSize(_ group: VideoCleanupGroup) -> Int { group.videos.reduce(0) { $0 + $1.originalSizeMB } }
    private func videoSavings(_ group: VideoCleanupGroup) -> Int { group.videos.reduce(0) { $0 + $1.balancedSavingsMB } }
    private func maxVideoDuration(_ group: VideoCleanupGroup) -> Double { group.videos.map(\.durationSeconds).max() ?? 0 }
    private func minVideoDuration(_ group: VideoCleanupGroup) -> Double { group.videos.map(\.durationSeconds).min() ?? 0 }
    private func maxVideoResolution(_ group: VideoCleanupGroup) -> Int { group.videos.map(\.resolutionSortRank).max() ?? 0 }
    private func selectedVideoCount(_ group: VideoCleanupGroup) -> Int { group.videos.filter { selectedVideoIDs.contains($0.id) }.count }
    private func screenRecordingCount(_ group: VideoCleanupGroup) -> Int { group.videos.filter { $0.badges.contains("Screen Recording") }.count }
    private func locationScore(_ videos: [VideoCleanupItem]) -> Int { videos.filter(\.hasLocation).count }
    private func locationSortKey(for group: VideoCleanupGroup) -> String {
        group.videos.map(locationSortKey(for:)).min() ?? "~Location Not Available"
    }
    private func locationSortKey(for video: VideoCleanupItem) -> String {
        guard video.hasLocation else { return "~Location Not Available" }
        if let readableLocation = MediaLocationService.cachedLocation(latitude: video.locationLatitude, longitude: video.locationLongitude) {
            return readableLocation.sortKey
        }
        return video.locationSortKey
    }
    private func validCreationTime(_ value: TimeInterval) -> TimeInterval? {
        value > 0 ? value : nil
    }

    private func primaryContactName(_ group: ContactCleanupGroup) -> String { group.contacts.first(where: \.isKeeper)?.displayName ?? group.contacts.first?.displayName ?? group.title }
    private func selectedContactCount(_ group: ContactCleanupGroup) -> Int { group.contacts.filter { selectedContactIDs.contains($0.id) }.count }
    private func contactCompletenessScore(_ group: ContactCleanupGroup) -> Int { group.contacts.map(\.qualityScore).max() ?? 0 }
    private func missingContactInfoScore(_ group: ContactCleanupGroup) -> Int { group.contacts.filter { $0.phoneNumber == nil || $0.emailAddress == nil || !$0.conflictFields.isEmpty }.count }
    private func contactMatchReasonScore(_ group: ContactCleanupGroup, contains term: String) -> Int { group.matchReason.localizedCaseInsensitiveContains(term) ? 1 : 0 }
    private func contactSourceScore(_ group: ContactCleanupGroup) -> Int { group.contacts.filter { $0.sourceAccount != nil }.count }

    private func applySortOption(_ option: ReviewSortOption) {
        withAnimation(.smooth(duration: 0.22)) {
            activeSortOption = option
            Self.persistSortOption(option, for: cluster.kind)
            isShowingSortSheet = false
        }
    }

    private static func persistedSortOption(for kind: ClusterKind) -> ReviewSortOption {
        let key = "reviewSortOption.\(kind.rawValue)"
        guard let rawValue = UserDefaults.standard.string(forKey: key), let option = ReviewSortOption(rawValue: rawValue) else { return .appRecommendations }
        return ReviewSortOption.options(for: kind).contains(option) ? option : .appRecommendations
    }

    private static func persistSortOption(_ option: ReviewSortOption, for kind: ClusterKind) {
        UserDefaults.standard.set(option.rawValue, forKey: "reviewSortOption.\(kind.rawValue)")
    }

    private func toggle(_ tile: PhotoTile) {
        guard !tile.isKeeper, !tile.isFavorite, isReviewable(tile) else { return }
        withAnimation(.snappy(duration: 0.18)) {
            if selectedTileIDs.contains(tile.id) {
                selectedTileIDs.remove(tile.id)
                userKeptPhotoIDs.insert(tile.id)
            } else {
                userKeptPhotoIDs.remove(tile.id)
                selectedTileIDs.insert(tile.id)
            }
        }
    }

    private func toggle(_ tile: PhotoTile, in group: CleanerPhotoGroup?) {
        guard !tile.isFavorite, isReviewable(tile) else { return }
        if let group, effectiveKeeperID(for: group) == tile.id { return }
        withAnimation(.snappy(duration: 0.18)) {
            if selectedTileIDs.contains(tile.id) {
                selectedTileIDs.remove(tile.id)
                userKeptPhotoIDs.insert(tile.id)
            } else {
                userKeptPhotoIDs.remove(tile.id)
                selectedTileIDs.insert(tile.id)
            }
        }
    }

    private func isReviewable(_ tile: PhotoTile) -> Bool {
        guard let assetIdentifier = tile.assetIdentifier else { return false }
        return !excludedMediaAssetIDs.contains(assetIdentifier)
    }

    private func markMediaUnavailable(_ assetIdentifier: String) {
        guard !assetIdentifier.isEmpty, !invalidMediaAssetIDs.contains(assetIdentifier) else { return }
        withAnimation(.snappy(duration: 0.18)) {
            invalidMediaAssetIDs.insert(assetIdentifier)
        }
        inaccessiblePhotoSkipCount += 1
    }

    private func pruneInvalidSelections() {
        let validPhotoIDs = Set(displayTiles.map(\.id))
        let validVideoIDs = Set(uniqueVideos.map(\.id))
        selectedTileIDs = selectedTileIDs.intersection(validPhotoIDs)
        selectedVideoIDs = selectedVideoIDs.intersection(validVideoIDs)
        viewModel.savePhotoSelection(selectedTileIDs, for: cluster.id)
        viewModel.saveVideoSelection(selectedVideoIDs, for: cluster.id)
    }

    private func validateVisibleMediaAssets() async {
        guard !isContactsCluster else { return }
        let sourceTiles = cluster.photoGroups.isEmpty ? cluster.tiles : cluster.photoGroups.flatMap(\.tiles)
        let photoIdentifiers = Array(Set(sourceTiles.compactMap(\.assetIdentifier)))
        let videoIdentifiers = Array(Set(cluster.videoGroups.flatMap { $0.videos.map(\.assetIdentifier) }))
        let invalidPhotoIDs = await Task.detached(priority: .userInitiated) {
            MediaReviewValidationService.invalidPhotoIdentifiers(from: photoIdentifiers)
        }.value
        let invalidVideoIDs = await Task.detached(priority: .userInitiated) {
            MediaReviewValidationService.invalidVideoIdentifiers(from: videoIdentifiers)
        }.value
        let invalidIDs = invalidPhotoIDs.union(invalidVideoIDs)
        guard !invalidIDs.isEmpty else { return }
        withAnimation(.snappy(duration: 0.18)) {
            invalidMediaAssetIDs.formUnion(invalidIDs)
        }
    }

    private func effectiveKeeperID(for group: CleanerPhotoGroup) -> String? {
        if cluster.kind.isManualPhotoReview { return nil }
        if noKeeperPhotoGroupIDs.contains(group.id) { return nil }
        if let overrideID = photoKeeperOverrides[group.id], group.tiles.contains(where: { $0.id == overrideID }) {
            return overrideID
        }
        if group.tiles.contains(where: { $0.id == group.recommendedKeeperID }) {
            return group.recommendedKeeperID
        }
        return group.tiles.first(where: { $0.isKeeper })?.id
    }

    private func photoPreviewContext(for tile: PhotoTile, in group: CleanerPhotoGroup?) -> PhotoPreviewContext {
        let currentKeeperID: String?
        let groupTileIDs: [String]
        let wouldDeleteEveryPhoto: Bool

        if let group {
            currentKeeperID = effectiveKeeperID(for: group)
            groupTileIDs = group.tiles.map(\.id)
            wouldDeleteEveryPhoto = selectedTileIDs.union([tile.id]).isSuperset(of: Set(groupTileIDs))
        } else {
            currentKeeperID = nil
            groupTileIDs = [tile.id]
            wouldDeleteEveryPhoto = false
        }

        return PhotoPreviewContext(
            tile: tile,
            groupID: group?.id,
            groupTitle: group?.title,
            groupTileIDs: groupTileIDs,
            isBestResult: currentKeeperID == tile.id || (group == nil && tile.isKeeper),
            isUserKept: userKeptTileIDs.contains(tile.id),
            canMakeBestResult: group != nil && !cluster.kind.isManualPhotoReview && currentKeeperID != tile.id && !tile.isFavorite,
            wouldDeleteEveryPhotoIfBestDeleted: wouldDeleteEveryPhoto
        )
    }

    private func keepPhoto(_ context: PhotoPreviewContext) {
        withAnimation(.snappy(duration: 0.18)) {
            selectedTileIDs.remove(context.tile.id)
            userKeptPhotoIDs.insert(context.tile.id)
        }
    }

    private func selectPhotoForDeletion(from context: PhotoPreviewContext) {
        guard !context.tile.isFavorite else { return }
        withAnimation(.snappy(duration: 0.18)) {
            if context.isBestResult, let groupID = context.groupID {
                noKeeperPhotoGroupIDs.insert(groupID)
                photoKeeperOverrides[groupID] = nil
            }
            userKeptPhotoIDs.remove(context.tile.id)
            selectedTileIDs.insert(context.tile.id)
        }
    }

    private func makeBestResult(from context: PhotoPreviewContext) {
        guard let groupID = context.groupID, !context.tile.isFavorite else { return }
        withAnimation(.snappy(duration: 0.22)) {
            photoKeeperOverrides[groupID] = context.tile.id
            noKeeperPhotoGroupIDs.remove(groupID)
            selectedTileIDs.remove(context.tile.id)
            userKeptPhotoIDs.insert(context.tile.id)
            for tileID in context.groupTileIDs where tileID != context.tile.id {
                userKeptPhotoIDs.remove(tileID)
            }
        }
    }

    private func requestBestResultDeletion(from context: PhotoPreviewContext) {
        selectPhotoForDeletion(from: context)
    }

    private func completePhotoReviewSafely() {
        let selectedTiles = displayTiles.filter { selectedTileIDs.contains($0.id) }
        let accessibleIDs = PhotoLibraryService.accessiblePhotoTileIDs(from: selectedTiles)
        let skippedCount = selectedTiles.count - accessibleIDs.count

        guard skippedCount == 0 else {
            withAnimation(.snappy(duration: 0.18)) {
                selectedTileIDs = selectedTileIDs.intersection(accessibleIDs)
                viewModel.savePhotoSelection(selectedTileIDs, for: cluster.id)
            }
            inaccessiblePhotoSkipCount = skippedCount
            return
        }

        let targets = selectedTiles.compactMap { tile -> MediaDeletionTarget? in
            guard let assetIdentifier = tile.assetIdentifier else { return nil }
            return MediaDeletionTarget(localIdentifier: assetIdentifier, mediaType: .photo)
        }
        guard !targets.isEmpty else {
            deleteErrorNotice = MediaDeletionErrorNotice(
                title: "Could Not Delete Items",
                message: "Memory Cleaner AI could not find Photos library asset IDs for the selected items. Your photos/videos were not changed.",
                canUpdatePhotoAccess: false
            )
            return
        }

        pendingDeleteRequest = MediaDeletionRequest(
            itemCount: targets.count,
            storageMB: selectedStorageMB,
            mediaLabel: targets.count == 1 ? "photo" : "photos",
            completionKind: .photoDeletion,
            targets: targets,
            sourcePhotoTileIDs: Set(selectedTiles.map(\.id)),
            shouldCompleteReviewAfterSuccess: false
        )
    }

    private func compressedSizeMB(for video: VideoCleanupItem) -> Int {
        VideoCompressionService.estimatedCompressedSizeMB(for: video, level: compressionLevel)
    }

    private func toggle(_ video: VideoCleanupItem) {
        guard !video.isProtected else { return }
        withAnimation(.snappy(duration: 0.18)) {
            if selectedVideoIDs.contains(video.id) {
                selectedVideoIDs.remove(video.id)
            } else {
                selectedVideoIDs.insert(video.id)
            }
        }
    }

    private func openPhotoSettings() {
        guard let settingsURL = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(settingsURL)
    }

    private func openPhotosApp() {
        guard let url = URL(string: "photos-redirect://") else { return }
        UIApplication.shared.open(url)
    }

    private func gatePremium(_ action: () -> Void) {
        if purchaseManager.isPremium {
            action()
        } else {
            isShowingPaywall = true
        }
    }

    private func confirmDeletionRequest(_ request: MediaDeletionRequest) {
        guard !isDeletingMedia else { return }
        guard purchaseManager.isPremium else { isShowingPaywall = true; return }
        pendingDeleteRequest = nil
        failedDeleteRequest = nil
        deleteErrorNotice = nil
        isDeletingMedia = true

        Task {
            do {
                let result = try await MediaDeletionService.moveToRecentlyDeleted(targets: request.targets)
                await MainActor.run {
                    handleDeletionResult(result, request: request)
                }
            } catch {
                await MainActor.run {
                    isDeletingMedia = false
                    failedDeleteRequest = request
                    deleteErrorNotice = MediaDeletionErrorNotice(
                        title: "Could Not Delete Items",
                        message: deletionErrorMessage(for: error),
                        canUpdatePhotoAccess: error is MediaDeletionFailure || !viewModel.access.canRead
                    )
                }
            }
        }
    }

    private func handleDeletionResult(_ result: MediaDeletionResult, request: MediaDeletionRequest) {
        isDeletingMedia = false
        let deletedIDs = Set(result.deletedTargets.map(\.localIdentifier))
        let failedIDs = Set(result.failedTargets.map(\.localIdentifier))
        let deletedStorageMB = estimatedDeletedStorageMB(deletedCount: result.deletedCount, requestedCount: max(1, result.requestedCount), requestedStorageMB: request.storageMB)

        if !deletedIDs.isEmpty {
            withAnimation(.snappy(duration: 0.22)) {
                deletedMediaAssetIDs.formUnion(deletedIDs)
                selectedTileIDs = selectedTileIDs.filter { tileID in
                    guard let tile = displayTiles.first(where: { $0.id == tileID }), let assetIdentifier = tile.assetIdentifier else { return !request.sourcePhotoTileIDs.contains(tileID) }
                    return !deletedIDs.contains(assetIdentifier)
                }
                selectedVideoIDs = selectedVideoIDs.filter { videoID in
                    guard let video = uniqueVideos.first(where: { $0.id == videoID }) else { return !request.sourceVideoIDs.contains(videoID) }
                    return !deletedIDs.contains(video.assetIdentifier)
                }
            }
            viewModel.applyDeletedMediaAssets(assetIdentifiers: deletedIDs, cleanedStorageMB: deletedStorageMB, itemCount: result.deletedCount)
            for record in accessibleCompressedVideoRecords where request.compressedRecordIDsToRemove.contains(record.id) || deletedIDs.contains(record.compressedAssetIdentifier ?? "") {
                viewModel.removeCompressedVideoRecord(record)
            }
        }

        if result.deletedCount == 0 {
            failedDeleteRequest = request
            deleteErrorNotice = MediaDeletionErrorNotice(
                title: "Could Not Delete Items",
                message: "Memory Cleaner AI could not move these items to Recently Deleted. Your photos/videos were not changed.",
                canUpdatePhotoAccess: !viewModel.access.canRead
            )
            return
        }

        if result.failedCount > 0 || !failedIDs.isEmpty {
            failedDeleteRequest = request.retryRequest(keepingOnly: failedIDs)
            cleanupCompletionNotice = MediaCleanupCompletionNotice(
                title: "Some Items Were Moved",
                itemCount: result.deletedCount,
                storageMB: deletedStorageMB,
                message: "\(result.deletedCount.compactCountFormatted) items were moved to Apple Photos > Recently Deleted. \(max(result.failedCount, failedIDs.count).compactCountFormatted) items could not be deleted and remain in your review queue.",
                kind: request.completionKind,
                shouldCompleteReview: false
            )
            return
        }

        cleanupCompletionNotice = MediaCleanupCompletionNotice(
            title: "Moved to Recently Deleted",
            itemCount: result.deletedCount,
            storageMB: deletedStorageMB,
            message: "\(result.deletedCount.compactCountFormatted) items were moved to Apple Photos > Recently Deleted. You can recover them there for a limited time, or permanently delete them there to free storage immediately.",
            kind: request.completionKind,
            shouldCompleteReview: request.shouldCompleteReviewAfterSuccess
        )
    }

    private func requestCompressedCopyDeletion(_ record: CompressedVideoRecord) {
        guard let compressedAssetIdentifier = record.compressedAssetIdentifier, !compressedAssetIdentifier.isEmpty else {
            deleteErrorNotice = MediaDeletionErrorNotice(
                title: "Could Not Delete Compressed Copy",
                message: "The compressed video asset could not be found in Photos. It was not changed.",
                canUpdatePhotoAccess: false
            )
            return
        }
        pendingDeleteRequest = MediaDeletionRequest(
            itemCount: 1,
            storageMB: record.compressedSizeMB,
            mediaLabel: "video",
            completionKind: .videoDeletion,
            targets: [MediaDeletionTarget(localIdentifier: compressedAssetIdentifier, mediaType: .video)],
            compressedRecordIDsToRemove: [record.id],
            shouldCompleteReviewAfterSuccess: false
        )
    }

    private func estimatedDeletedStorageMB(deletedCount: Int, requestedCount: Int, requestedStorageMB: Int) -> Int {
        guard requestedCount > 0, deletedCount < requestedCount else { return requestedStorageMB }
        return max(0, Int((Double(requestedStorageMB) * (Double(deletedCount) / Double(requestedCount))).rounded()))
    }

    private func deletionErrorMessage(for error: Error) -> String {
        let fallback = "Memory Cleaner AI could not move these items to Recently Deleted. Your photos/videos were not changed."
        guard let localizedError = error as? LocalizedError else { return fallback }
        return localizedError.errorDescription ?? fallback
    }

    private func prepareVideoCompressionPreview() {
        let selected = selectedVideos
        let accessibleIDs = VideoLibraryService.accessibleVideoIDs(from: selected)
        let skippedCount = selected.count - accessibleIDs.count

        guard skippedCount == 0 else {
            withAnimation(.snappy(duration: 0.18)) {
                selectedVideoIDs = selectedVideoIDs.intersection(accessibleIDs)
                viewModel.saveVideoSelection(selectedVideoIDs, for: cluster.id)
            }
            inaccessiblePhotoSkipCount = skippedCount
            return
        }

        guard !selected.isEmpty else { return }
        isShowingVideoCompressionPreview = true
    }

    private func completeVideoCompression(moveOriginalToRecentlyDeleted: Bool) {
        guard purchaseManager.isPremium else { isShowingPaywall = true; return }
        let candidateVideos = selectedVideos
        let accessibleIDs = VideoLibraryService.accessibleVideoIDs(from: candidateVideos)
        let skippedCount = candidateVideos.count - accessibleIDs.count
        guard skippedCount == 0 else {
            withAnimation(.snappy(duration: 0.18)) {
                selectedVideoIDs = selectedVideoIDs.intersection(accessibleIDs)
                viewModel.saveVideoSelection(selectedVideoIDs, for: cluster.id)
            }
            isCompressingBatchVideos = false
            batchCompressionProgress = nil
            CompressionWakeLock.release("batch-compression")
            inaccessiblePhotoSkipCount = skippedCount
            return
        }

        let videos = candidateVideos
        let level = compressionLevel
        guard !videos.isEmpty, !isCompressingBatchVideos else { return }
        let startedAt = Date()
        let totalEstimatedSeconds = VideoCompressionTimeEstimator.estimatedSeconds(for: videos, level: level)
        isCompressingBatchVideos = true
        CompressionWakeLock.acquire("batch-compression")
        compressionErrorMessage = nil
        batchCompressionProgress = BatchVideoCompressionProgressState(
            video: videos[0],
            index: 1,
            total: videos.count,
            level: level,
            progress: VideoCompressionProgress(stage: .preparingVideo, fraction: 0.0, isEstimated: false),
            startedAt: startedAt,
            totalEstimatedSeconds: totalEstimatedSeconds
        )

        Task {
            do {
                var results: [SavedCompressedVideoResult] = []
                for (offset, video) in videos.enumerated() {
                    let currentIndex = offset + 1
                    await MainActor.run {
                        batchCompressionProgress = BatchVideoCompressionProgressState(
                            video: video,
                            index: currentIndex,
                            total: videos.count,
                            level: level,
                            progress: VideoCompressionProgress(stage: .preparingVideo, fraction: 0.0, isEstimated: false),
                            startedAt: startedAt,
                            totalEstimatedSeconds: totalEstimatedSeconds
                        )
                    }
                    let result = try await VideoCompressionService.compressAndSave(video: video, level: level) { progress in
                        await MainActor.run {
                            batchCompressionProgress = BatchVideoCompressionProgressState(
                                video: video,
                                index: currentIndex,
                                total: videos.count,
                                level: level,
                                progress: progress,
                                startedAt: startedAt,
                                totalEstimatedSeconds: totalEstimatedSeconds
                            )
                        }
                    }
                    if moveOriginalToRecentlyDeleted {
                        try await VideoCompressionService.moveOriginalToRecentlyDeleted(video: video)
                    }
                    results.append(result)
                }

                viewModel.recordCompressedVideos(results, moveOriginalToRecentlyDeleted: moveOriginalToRecentlyDeleted)
                if moveOriginalToRecentlyDeleted {
                    viewModel.applyDeletedMediaAssets(
                        assetIdentifiers: Set(results.map { $0.originalVideo.assetIdentifier }),
                        cleanedStorageMB: 0,
                        itemCount: results.count
                    )
                }
                isCompressingBatchVideos = false
                CompressionWakeLock.release("batch-compression")
                batchCompressionProgress = nil
                isShowingVideoCompressionPreview = false
                cleanupCompletionNotice = MediaCleanupCompletionNotice(
                    title: "Compression Complete",
                    itemCount: results.count,
                    storageMB: results.reduce(0) { $0 + $1.storageSavedMB },
                    message: moveOriginalToRecentlyDeleted ? "Compressed videos were saved to your Photos library. The original high-quality videos were moved to Apple Photos > Recently Deleted only after the compressed copies were saved." : "Compressed videos were saved to your Photos library. Originals are still kept so you can compare quality before deleting anything.",
                    kind: .videoCompression,
                    shouldCompleteReview: true
                )
            } catch {
                isCompressingBatchVideos = false
                CompressionWakeLock.release("batch-compression")
                batchCompressionProgress = nil
                compressionErrorMessage = error.localizedDescription
            }
        }
    }

    private func finishCleanupCompletion(_ notice: MediaCleanupCompletionNotice) {
        cleanupCompletionNotice = nil
        if notice.shouldCompleteReview {
            withAnimation(.snappy) {
                viewModel.completeReview(for: cluster)
            }
        }
    }

    private func performContactMerge(_ preview: ContactMergePreview) {
        guard !isUpdatingContacts else { return }
        guard purchaseManager.isPremium else { isShowingPaywall = true; return }
        guard viewModel.contactAccess.canRead else {
            contactOperationError = ContactOperationError.contactsPermission()
            return
        }
        guard preview.sourceContactIdentifiers.count >= 2 else {
            contactOperationError = ContactOperationError(title: "Could Not Merge Contacts", message: "Select at least two contacts in this duplicate group before merging.", canOpenSettings: false)
            return
        }

        isUpdatingContacts = true
        Task {
            do {
                let result = try await ContactCleanupService.mergeContacts(sourceIdentifiers: Array(preview.sourceContactIdentifiers))
                await MainActor.run {
                    removedContactIdentifiers.formUnion(result.removedContactIdentifiers)
                    selectedContactIDs.subtract(preview.sourceContacts.map(\.id))
                    viewModel.applyMergedContactIdentifiers(result.removedContactIdentifiers)
                    contactOperationNotice = ContactOperationNotice(
                        title: "Contacts Merged",
                        message: "Your selected duplicate contacts were merged successfully. Unique phone numbers, emails, addresses, photos, and other details were preserved."
                    )
                }
                await viewModel.refreshDuplicateContactsOnly()
                await MainActor.run { isUpdatingContacts = false }
            } catch {
                await MainActor.run {
                    isUpdatingContacts = false
                    contactOperationError = ContactOperationError.from(error)
                }
            }
        }
    }

    private func performBulkContactMerge(_ bulkPreview: ContactBulkMergePreview) {
        guard !isUpdatingContacts else { return }
        guard purchaseManager.isPremium else { isShowingPaywall = true; return }
        guard viewModel.contactAccess.canRead else {
            contactOperationError = ContactOperationError.contactsPermission()
            return
        }
        let previews = bulkPreview.previews.filter { $0.sourceContactIdentifiers.count >= 2 }
        guard !previews.isEmpty else {
            contactOperationError = ContactOperationError(title: "Could Not Merge Contacts", message: "Select at least one duplicate group with two or more included contacts before merging.", canOpenSettings: false)
            return
        }

        isUpdatingContacts = true
        Task {
            var mergedGroups = 0
            var removedIdentifiers = Set<String>()
            do {
                for preview in previews {
                    let result = try await ContactCleanupService.mergeContacts(sourceIdentifiers: Array(preview.sourceContactIdentifiers))
                    mergedGroups += 1
                    removedIdentifiers.formUnion(result.removedContactIdentifiers)
                }
                await MainActor.run {
                    removedContactIdentifiers.formUnion(removedIdentifiers)
                    selectedContactIDs.removeAll()
                    viewModel.applyMergedContactIdentifiers(removedIdentifiers)
                    contactOperationNotice = ContactOperationNotice(
                        title: "Contacts Merged",
                        message: "\(mergedGroups.compactCountFormatted) duplicate contact groups were merged successfully. Unique contact information was preserved."
                    )
                }
                await viewModel.refreshDuplicateContactsOnly()
                await MainActor.run { isUpdatingContacts = false }
            } catch {
                await MainActor.run {
                    isUpdatingContacts = false
                    contactOperationError = ContactOperationError.from(error)
                }
            }
        }
    }

    private func performContactDelete(_ contact: ContactCleanupItem) {
        guard !isUpdatingContacts else { return }
        guard purchaseManager.isPremium else { isShowingPaywall = true; return }
        guard viewModel.contactAccess.canRead else {
            contactOperationError = ContactOperationError.contactsPermission()
            return
        }

        isUpdatingContacts = true
        Task {
            do {
                let result = try await ContactCleanupService.deleteContact(identifier: contact.contactIdentifier)
                await MainActor.run {
                    removedContactIdentifiers.insert(result.deletedContactIdentifier)
                    selectedContactIDs.remove(contact.id)
                    viewModel.applyDeletedContactIdentifier(result.deletedContactIdentifier)
                    contactOperationNotice = ContactOperationNotice(
                        title: "Contact Deleted",
                        message: "\(contact.displayName) was deleted from your Contacts app. This contact’s information was not merged."
                    )
                }
                await viewModel.refreshDuplicateContactsOnly()
                await MainActor.run { isUpdatingContacts = false }
            } catch {
                await MainActor.run {
                    isUpdatingContacts = false
                    contactOperationError = ContactOperationError.from(error, fallbackTitle: "Could Not Delete Contact", fallbackMessage: "This contact was not changed.")
                }
            }
        }
    }

    private func handleContactsPermissionAction() {
        if viewModel.contactAccess == .notDetermined {
            Task {
                viewModel.contactAccess = await ContactCleanupService.requestAccess()
                if viewModel.contactAccess.canRead {
                    viewModel.startScanFromUserAction()
                }
            }
            return
        }

        guard let settingsURL = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(settingsURL)
    }
}

private struct SortReviewSheetView: View {
    let kind: ClusterKind
    let selectedOption: ReviewSortOption
    let onSelect: (ReviewSortOption) -> Void
    @Environment(\.dismiss) private var dismiss

    private var options: [ReviewSortOption] {
        ReviewSortOption.options(for: kind)
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [AppPalette.secondaryBackground, AppPalette.background, .black],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header

                    LazyVStack(spacing: 10) {
                        ForEach(options) { option in
                            Button {
                                onSelect(option)
                            } label: {
                                sortOptionRow(option)
                            }
                            .buttonStyle(PremiumPressButtonStyle())
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
        }
        .tint(AppPalette.acid)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Sort Review")
                    .font(.system(.title2, weight: .black).width(.compressed))
                    .foregroundStyle(AppPalette.primaryText)
                Text("Change the order without changing selected items, keep recommendations, or cleanup logic.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineSpacing(2)
            }

            Spacer(minLength: 10)

            Button("Cancel") {
                dismiss()
            }
            .font(.headline.weight(.black))
            .foregroundStyle(AppPalette.acid)
            .frame(minHeight: 44)
        }
        .padding(18)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(AppPalette.acid.opacity(0.18))
                .frame(width: 150, height: 150)
                .blur(radius: 32)
                .offset(x: 58, y: -76)
        }
        .memoryCard(cornerRadius: 30)
    }

    private func sortOptionRow(_ option: ReviewSortOption) -> some View {
        let isSelected = selectedOption == option

        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.title3.weight(.black))
                .foregroundStyle(isSelected ? AppPalette.acid : AppPalette.secondaryText)
                .symbolEffect(.pulse, value: isSelected)
                .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 5) {
                Text(option.title(for: kind))
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                    .multilineTextAlignment(.leading)
                Text(option.description(for: kind))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineSpacing(2)
                    .multilineTextAlignment(.leading)
            }

            Spacer(minLength: 0)
        }
        .padding(15)
        .background(isSelected ? AppPalette.acid.opacity(0.12) : AppPalette.elevatedBase.opacity(0.54), in: .rect(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(isSelected ? AppPalette.acid : AppPalette.border.opacity(0.56), lineWidth: isSelected ? 2 : 1)
        }
        .shadow(color: isSelected ? AppPalette.acid.opacity(0.16) : .black.opacity(0.22), radius: isSelected ? 14 : 8, y: 6)
        .contentShape(.rect(cornerRadius: 24, style: .continuous))
    }
}

private struct ContactCleanupGroupView: View {
    let group: ContactCleanupGroup
    @Binding var selectedContactIDs: Set<String>
    let onReviewMerge: (ContactCleanupGroup) -> Void
    let onDeleteContact: (ContactCleanupItem) -> Void
    @State private var expandedContactIDs: Set<String> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            groupHeader

            LazyVStack(spacing: 12) {
                ForEach(group.contacts) { contact in
                    ContactCleanupRowView(
                        contact: contact,
                        isSelected: selectedContactIDs.contains(contact.id),
                        isExpanded: expandedContactIDs.contains(contact.id),
                        onToggleSelection: { toggle(contact) },
                        onToggleExpanded: { toggleExpanded(contact) },
                        onDeleteContact: { onDeleteContact(contact) }
                    )
                }
            }

            VStack(spacing: 10) {
                Button {
                    onReviewMerge(group)
                } label: {
                    Label("Review & Merge This Group", systemImage: "person.2.fill")
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(AppPalette.actionGradient, in: .rect(cornerRadius: 26, style: .continuous))
                        .overlay { RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(AppPalette.primaryText.opacity(0.18), lineWidth: 1) }
                        .shadow(color: AppPalette.acid.opacity(0.22), radius: 14, y: 8)
                }
                .buttonStyle(PremiumPressButtonStyle())
                .accessibilityLabel("Review and merge this duplicate contact group")

                Button {
                    toggleGroupSelection()
                } label: {
                    Label(isGroupSelected ? "Deselect This Group" : "Select This Group", systemImage: isGroupSelected ? "checkmark.circle.fill" : "circle")
                        .font(.caption.weight(.black))
                        .foregroundStyle(isGroupSelected ? AppPalette.ink : AppPalette.acid)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(isGroupSelected ? AppPalette.actionGradient : LinearGradient(colors: [AppPalette.elevatedBase.opacity(0.72), AppPalette.background.opacity(0.62)], startPoint: .topLeading, endPoint: .bottomTrailing), in: .rect(cornerRadius: 22, style: .continuous))
                        .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(isGroupSelected ? AppPalette.primaryText.opacity(0.18) : AppPalette.border.opacity(0.54), lineWidth: 1) }
                }
                .buttonStyle(PremiumPressButtonStyle())
            }
        }
        .padding(16)
        .background(AppPalette.elevatedBase.opacity(0.54), in: .rect(cornerRadius: 28, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(AppPalette.border.opacity(0.56), lineWidth: 1)
        }
        .shadow(color: AppPalette.background.opacity(0.42), radius: 14, y: 8)
    }

    private var groupHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(group.title)
                        .font(.system(.title3, weight: .black).width(.condensed))
                        .foregroundStyle(AppPalette.primaryText)
                    Text(group.subtitle)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineSpacing(2)
                }
                Spacer(minLength: 8)
                Text(group.confidence.contactConfidenceLabelForReview)
                    .font(.caption2.weight(.black))
                    .foregroundStyle(AppPalette.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(AppPalette.actionGradient, in: .capsule)
                    .overlay { Capsule().stroke(AppPalette.primaryText.opacity(0.20), lineWidth: 1) }
            }

            HStack(spacing: 8) {
                Label("Match reason: \(group.matchReason)", systemImage: "link.badge.plus")
                Text("•")
                Text("\(selectedInGroupCount)/\(group.contacts.count) selected")
            }
            .font(.caption.weight(.black))
            .foregroundStyle(AppPalette.secondaryText)
            .lineLimit(2)

            Text("Select this group, then exclude any bad card you do not want merged. You can also delete one individual duplicate after confirmation.")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppPalette.mutedText)
                .lineSpacing(2)
        }
    }

    private var groupContactIDs: Set<String> {
        Set(group.contacts.map(\.id))
    }

    private var isGroupSelected: Bool {
        !groupContactIDs.isEmpty && groupContactIDs.isSubset(of: selectedContactIDs)
    }

    private var selectedInGroupCount: Int {
        selectedContactIDs.intersection(groupContactIDs).count
    }

    private func toggleGroupSelection() {
        withAnimation(.snappy(duration: 0.18)) {
            if isGroupSelected {
                selectedContactIDs.subtract(groupContactIDs)
            } else {
                selectedContactIDs.formUnion(groupContactIDs)
            }
        }
    }

    private func toggle(_ contact: ContactCleanupItem) {
        guard !contact.isProtected else { return }
        withAnimation(.snappy(duration: 0.18)) {
            if selectedContactIDs.contains(contact.id) {
                selectedContactIDs.remove(contact.id)
            } else {
                selectedContactIDs.insert(contact.id)
            }
        }
    }

    private func toggleExpanded(_ contact: ContactCleanupItem) {
        withAnimation(.snappy(duration: 0.22)) {
            if expandedContactIDs.contains(contact.id) {
                expandedContactIDs.remove(contact.id)
            } else {
                expandedContactIDs.insert(contact.id)
            }
        }
    }
}

private struct ContactCleanupRowView: View {
    let contact: ContactCleanupItem
    let isSelected: Bool
    let isExpanded: Bool
    let onToggleSelection: () -> Void
    let onToggleExpanded: () -> Void
    let onDeleteContact: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                avatar

                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top, spacing: 8) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(contact.displayName)
                                .font(.headline.weight(.black))
                                .foregroundStyle(AppPalette.primaryText)
                                .lineLimit(2)
                            Text(isSelected ? "Included in merge" : "Excluded from merge")
                                .font(.caption.weight(.black))
                                .foregroundStyle(isSelected ? AppPalette.acid : AppPalette.secondaryText)
                        }
                        Spacer(minLength: 4)
                        Button {
                            onToggleSelection()
                        } label: {
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .font(.title2.weight(.black))
                                .foregroundStyle(isSelected ? AppPalette.acid : AppPalette.secondaryText)
                                .symbolEffect(.pulse, value: isSelected)
                                .frame(width: 44, height: 44)
                                .background(AppPalette.background.opacity(0.56), in: .circle)
                                .overlay { Circle().stroke(isSelected ? AppPalette.acid.opacity(0.75) : AppPalette.border.opacity(0.62), lineWidth: 1) }
                                .shadow(color: isSelected ? AppPalette.acid.opacity(0.42) : .black.opacity(0.22), radius: 8, y: 5)
                        }
                        .buttonStyle(PremiumPressButtonStyle())
                        .accessibilityLabel(isSelected ? "Exclude contact from merge" : "Include contact in merge")
                    }

                    compactFacts
                    badgeRow
                }
            }

            Button {
                onToggleExpanded()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: isExpanded ? "chevron.up.circle.fill" : "chevron.down.circle.fill")
                        .font(.caption.weight(.black))
                    Text(isExpanded ? "Hide Details" : "View Details")
                        .font(.caption.weight(.black))
                    Spacer()
                    Text("\(contact.detailSections.reduce(0) { $0 + $1.fields.count }) fields")
                        .font(.caption2.weight(.black))
                        .foregroundStyle(AppPalette.secondaryText)
                }
                .foregroundStyle(AppPalette.acid)
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isExpanded ? "Hide contact details" : "View all contact details")

            if isExpanded {
                VStack(spacing: 12) {
                    ContactDetailSectionsView(sections: contact.detailSections)
                    HStack(spacing: 10) {
                        Button(isSelected ? "Exclude From Merge" : "Include In Merge") {
                            onToggleSelection()
                        }
                        .font(.caption.weight(.black))
                        .foregroundStyle(isSelected ? AppPalette.acid : AppPalette.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(isSelected ? LinearGradient(colors: [AppPalette.elevatedBase.opacity(0.72), AppPalette.background.opacity(0.62)], startPoint: .topLeading, endPoint: .bottomTrailing) : AppPalette.actionGradient, in: .rect(cornerRadius: 22, style: .continuous))
                        .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(AppPalette.border.opacity(0.50), lineWidth: 1) }

                        Button("Delete This Contact", role: .destructive) {
                            onDeleteContact()
                        }
                        .font(.caption.weight(.black))
                        .foregroundStyle(.red.opacity(0.95))
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(AppPalette.background.opacity(0.58), in: .rect(cornerRadius: 22, style: .continuous))
                        .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.red.opacity(0.38), lineWidth: 1) }
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(14)
        .background(contact.isKeeper ? AppPalette.acid.opacity(0.12) : AppPalette.background.opacity(0.50), in: .rect(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(contact.isKeeper ? AppPalette.acid : (isSelected ? AppPalette.acid : AppPalette.border.opacity(0.54)), lineWidth: (isSelected || contact.isKeeper) ? 2 : 1)
        }
        .shadow(color: (isSelected || contact.isKeeper) ? AppPalette.acid.opacity(0.17) : .black.opacity(0.22), radius: (isSelected || contact.isKeeper) ? 14 : 8, y: 6)
        .scaleEffect(isSelected ? 1.006 : 1)
        .animation(.snappy(duration: 0.18), value: isSelected)
        .animation(.snappy(duration: 0.22), value: isExpanded)
    }

    private var avatar: some View {
        ZStack(alignment: .bottomTrailing) {
            ContactAvatarImage(contact: contact, size: 54, isHighlighted: isSelected || contact.isKeeper)
            if contact.contactPhotoAvailable {
                Image(systemName: "photo.fill")
                    .font(.system(size: 9, weight: .black))
                    .foregroundStyle(AppPalette.ink)
                    .frame(width: 18, height: 18)
                    .background(AppPalette.actionGradient, in: .circle)
            }
        }
    }

    private var compactFacts: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let phoneNumber = contact.phoneNumber {
                Label(phoneNumber, systemImage: "phone.fill")
            }
            if let emailAddress = contact.emailAddress {
                Label(emailAddress, systemImage: "envelope.fill")
            }
            if let organization = contact.organization {
                Label(organization, systemImage: "building.2.fill")
            }
            if contact.phoneNumber == nil && contact.emailAddress == nil && contact.organization == nil {
                Label("No phone, email, or company on this card", systemImage: "exclamationmark.triangle.fill")
            }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(AppPalette.mutedText)
        .lineLimit(2)
    }

    @ViewBuilder
    private var badgeRow: some View {
        if !contact.badges.isEmpty {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 74), spacing: 5)], alignment: .leading, spacing: 5) {
                ForEach(Array(contact.badges.prefix(5)), id: \.self) { badge in
                    badgeView(badge)
                }
            }
        }
    }

    private func badgeView(_ badge: String) -> some View {
        Text(badge)
            .font(.system(size: 9, weight: .black, design: .rounded))
            .foregroundStyle(badge.localizedCaseInsensitiveContains("Recommended") ? AppPalette.ink : AppPalette.primaryText)
            .lineLimit(1)
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(badge.localizedCaseInsensitiveContains("Recommended") ? AppPalette.actionGradient : LinearGradient(colors: [AppPalette.background.opacity(0.76), AppPalette.background.opacity(0.76)], startPoint: .topLeading, endPoint: .bottomTrailing), in: .capsule)
            .overlay { Capsule().stroke(AppPalette.border.opacity(0.48), lineWidth: 1) }
    }
}

private struct ContactDetailSectionsView: View {
    let sections: [ContactDetailSection]

    var body: some View {
        if sections.isEmpty {
            Text("No additional fields are available for this contact.")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppPalette.secondaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(AppPalette.background.opacity(0.46), in: .rect(cornerRadius: 18, style: .continuous))
        } else {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(sections) { section in
                    ContactDetailSectionView(section: section)
                }
            }
        }
    }
}

private struct ContactDetailSectionView: View {
    let section: ContactDetailSection

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(section.title, systemImage: section.iconName)
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.acid)
            VStack(alignment: .leading, spacing: 6) {
                ForEach(section.fields) { field in
                    HStack(alignment: .top, spacing: 8) {
                        Text(field.label)
                            .font(.caption2.weight(.black))
                            .foregroundStyle(AppPalette.secondaryText)
                            .frame(width: 86, alignment: .leading)
                        Text(field.value)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppPalette.primaryText)
                            .multilineTextAlignment(.leading)
                            .textSelection(.enabled)
                        Spacer(minLength: 0)
                    }
                }
            }
        }
        .padding(12)
        .background(AppPalette.background.opacity(0.44), in: .rect(cornerRadius: 18, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AppPalette.border.opacity(0.42), lineWidth: 1) }
    }
}

private enum ContactMergePreviewMode: Sendable {
    case singleGroup
    case bulkGroup
}

private struct ContactMergePreviewSheetView: View {
    let preview: ContactMergePreview
    let mode: ContactMergePreviewMode
    let onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            LinearGradient(colors: [AppPalette.secondaryBackground, AppPalette.background, .black], startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    preservationCard
                    finalContactCard

                    if preview.hasConflicts {
                        conflictCard
                    }

                    sourceContactsCard
                    cautionCard
                    actionButtons
                }
                .padding(20)
                .padding(.bottom, 18)
            }
            .scrollIndicators(.hidden)
        }
        .tint(AppPalette.acid)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 14) {
            if let primaryContact = preview.sourceContacts.first(where: { $0.displayName == preview.primaryName }) ?? preview.sourceContacts.first {
                ContactAvatarImage(contact: primaryContact, size: 62, isHighlighted: true)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Merge Preview")
                    .font(.system(.title2, weight: .black).width(.compressed))
                    .foregroundStyle(AppPalette.primaryText)
                Text("Final merged contact: \(preview.primaryName)")
                    .font(.subheadline.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                Text("\(preview.selectedContactCount) of \(preview.contactCount) contacts included • \(preview.confidenceLabel) • \(preview.matchReason)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineSpacing(2)
            }

            Spacer(minLength: 8)

            Button("Close") { dismiss() }
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(minHeight: 44)
        }
        .padding(18)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(AppPalette.acid.opacity(0.18))
                .frame(width: 150, height: 150)
                .blur(radius: 32)
                .offset(x: 58, y: -76)
        }
        .memoryCard(cornerRadius: 30)
    }

    private var preservationCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "checkmark.shield.fill")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 44, height: 44)
                .background(AppPalette.actionGradient, in: .circle)
                .shadow(color: AppPalette.acid.opacity(0.24), radius: 12, y: 7)

            VStack(alignment: .leading, spacing: 5) {
                Text("No Information Will Be Deleted")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Text("Unique phone numbers, emails, addresses, birthdays, company fields, websites, and social profiles are preserved. Exact duplicate field values are collapsed only in this preview.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineSpacing(2)
            }
        }
        .padding(16)
        .memoryCard(cornerRadius: 24)
    }

    private var finalContactCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Final Merged Contact")
                        .font(.system(.title3, weight: .black).width(.compressed))
                        .foregroundStyle(AppPalette.primaryText)
                    Text("\(preview.uniqueFieldCount) unique fields preserved")
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppPalette.acid)
                }
                Spacer()
                Text(preview.primaryName)
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(AppPalette.actionGradient, in: .capsule)
            }

            ContactDetailSectionsView(sections: preview.mergedSections)
        }
        .padding(16)
        .memoryCard(cornerRadius: 28)
    }

    private var conflictCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Conflicts Need Review", systemImage: "exclamationmark.triangle.fill")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.acid)
            Text("When fields conflict, Memory Cleaner AI keeps the primary value visible and preserves other values in the merge review instead of silently discarding them.")
                .font(.caption.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .lineSpacing(2)
            ContactDetailSectionsView(sections: preview.conflictSections)
        }
        .padding(16)
        .memoryCard(cornerRadius: 26)
    }

    private var sourceContactsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Source Contacts")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.primaryText)
            Text("These are the contact cards that will be combined into the final merged contact.")
                .font(.caption.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
            ForEach(preview.sourceContacts) { contact in
                HStack(spacing: 10) {
                    ContactAvatarImage(contact: contact, size: 34, isHighlighted: contact.isKeeper)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(contact.displayName)
                            .font(.caption.weight(.black))
                            .foregroundStyle(AppPalette.primaryText)
                        Text(contact.detailFields.isEmpty ? "No extra fields" : contact.detailFields.joined(separator: " • "))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(AppPalette.secondaryText)
                            .lineLimit(2)
                    }
                    Spacer()
                    if contact.isKeeper {
                        Text("Primary")
                            .font(.system(size: 9, weight: .black, design: .rounded))
                            .foregroundStyle(AppPalette.ink)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4)
                            .background(AppPalette.actionGradient, in: .capsule)
                    }
                }
                .padding(10)
                .background(AppPalette.background.opacity(0.46), in: .rect(cornerRadius: 17, style: .continuous))
            }
        }
        .padding(16)
        .memoryCard(cornerRadius: 26)
    }

    private var cautionCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "icloud.and.arrow.up.fill")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.acid)
            Text("Please review carefully. Contact changes may sync across iCloud, Gmail, Outlook, Exchange, or other connected accounts. Nothing is merged until you confirm.")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppPalette.secondaryText)
                .lineSpacing(2)
        }
        .padding(14)
        .background(AppPalette.elevatedBase.opacity(0.48), in: .rect(cornerRadius: 22, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(AppPalette.border.opacity(0.48), lineWidth: 1) }
    }

    private var actionButtons: some View {
        VStack(spacing: 10) {
            Button {
                dismiss()
                onConfirm()
            } label: {
                Label(mode == .singleGroup ? "Confirm Merge" : "Confirm This Merge", systemImage: "checkmark.seal.fill")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 28, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(AppPalette.primaryText.opacity(0.20), lineWidth: 1) }
                    .shadow(color: AppPalette.acid.opacity(0.26), radius: 18, y: 10)
            }
            .buttonStyle(PremiumPressButtonStyle())

            Button("Edit Selection") {
                dismiss()
            }
            .font(.footnote.weight(.black))
            .foregroundStyle(AppPalette.acid)
            .frame(minHeight: 44)
        }
    }
}

private struct ContactBulkMergePreviewSheetView: View {
    let bulkPreview: ContactBulkMergePreview
    let onReviewGroup: (ContactMergePreview) -> Void
    let onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            LinearGradient(colors: [AppPalette.secondaryBackground, AppPalette.background, .black], startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    summaryCard
                    mergeList
                    safetyCard
                    actionButtons
                }
                .padding(20)
                .padding(.bottom, 18)
            }
            .scrollIndicators(.hidden)
        }
        .tint(AppPalette.acid)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "person.2.badge.gearshape.fill")
                .font(.system(size: 30, weight: .black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 58, height: 58)
                .background(AppPalette.actionGradient, in: .circle)
                .shadow(color: AppPalette.acid.opacity(0.28), radius: 18, y: 8)

            VStack(alignment: .leading, spacing: 6) {
                Text("Review All Recommended Merges")
                    .font(.system(.title2, weight: .black).width(.compressed))
                    .foregroundStyle(AppPalette.primaryText)
                Text("Review each duplicate group before confirming bulk merge.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineSpacing(2)
            }
            Spacer(minLength: 8)
            Button("Close") { dismiss() }
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(minHeight: 44)
        }
        .padding(18)
        .memoryCard(cornerRadius: 30)
    }

    private var summaryCard: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 118), spacing: 10)], spacing: 10) {
            bulkMetric("Groups", value: "\(bulkPreview.groupCount)")
            bulkMetric("Contacts", value: "\(bulkPreview.sourceContactCount)")
            bulkMetric("Fields Preserved", value: "\(bulkPreview.uniqueFieldCount)")
        }
        .padding(16)
        .memoryCard(cornerRadius: 26)
    }

    private var mergeList: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Selected Merge Groups")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.primaryText)
            ForEach(bulkPreview.previews) { preview in
                Button {
                    onReviewGroup(preview)
                } label: {
                    HStack(spacing: 12) {
                        if let primaryContact = preview.sourceContacts.first(where: { $0.displayName == preview.primaryName }) ?? preview.sourceContacts.first {
                            ContactAvatarImage(contact: primaryContact, size: 40, isHighlighted: true)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(preview.primaryName)
                                .font(.headline.weight(.black))
                                .foregroundStyle(AppPalette.primaryText)
                            Text("\(preview.selectedContactCount) contacts • \(preview.uniqueFieldCount) fields preserved • \(preview.matchReason)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppPalette.mutedText)
                                .lineLimit(2)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.black))
                            .foregroundStyle(AppPalette.acid)
                    }
                    .padding(13)
                    .background(AppPalette.background.opacity(0.50), in: .rect(cornerRadius: 20, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(AppPalette.border.opacity(0.52), lineWidth: 1) }
                }
                .buttonStyle(PremiumPressButtonStyle())
                .accessibilityLabel("Review merge preview for \(preview.primaryName)")
            }
        }
        .padding(16)
        .memoryCard(cornerRadius: 26)
    }

    private var safetyCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "checkmark.shield.fill")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 44, height: 44)
                .background(AppPalette.actionGradient, in: .circle)
            Text("Bulk merge still requires confirmation. Unique values are preserved for every selected group, and exact duplicate field entries are the only values collapsed.")
                .font(.caption.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .lineSpacing(2)
        }
        .padding(16)
        .memoryCard(cornerRadius: 24)
    }

    private var actionButtons: some View {
        VStack(spacing: 10) {
            Button {
                dismiss()
                onConfirm()
            } label: {
                Label("Confirm Selected Merges", systemImage: "checkmark.seal.fill")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 28, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(AppPalette.primaryText.opacity(0.20), lineWidth: 1) }
                    .shadow(color: AppPalette.acid.opacity(0.26), radius: 18, y: 10)
            }
            .buttonStyle(PremiumPressButtonStyle())

            Button("Cancel") { dismiss() }
                .font(.footnote.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(minHeight: 44)
        }
    }

    private func bulkMetric(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.system(.headline, weight: .black).width(.condensed))
                .foregroundStyle(AppPalette.primaryText)
            Text(title)
                .font(.caption2.weight(.black))
                .foregroundStyle(AppPalette.mutedText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .premiumGlassControl(cornerRadius: 17)
    }
}

private extension Double {
    var contactConfidenceLabelForReview: String {
        if self >= 0.96 { return "High Match" }
        if self >= 0.90 { return "Strong Match" }
        if self >= 0.82 { return "Needs Review" }
        return "Manual Review"
    }
}

private struct SimilarPhotoGroupView: View {
    let group: CleanerPhotoGroup
    let effectiveKeeperID: String?
    @Binding var selectedTileIDs: Set<String>
    let userKeptTileIDs: Set<String>
    let onPreview: (PhotoTile) -> Void
    let onToggleSelection: (PhotoTile) -> Void
    let onUnavailable: (String) -> Void

    private let cardWidth: CGFloat = 286

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(group.title)
                            .font(.system(.title3, weight: .black).width(.condensed))
                            .foregroundStyle(AppPalette.primaryText)
                        Text(group.subtitle)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppPalette.mutedText)
                            .lineSpacing(2)
                    }
                    Spacer(minLength: 8)
                    Text("Potential savings: \(group.reclaimableMB.storageFormatted)")
                        .font(.caption2.weight(.black))
                        .foregroundStyle(AppPalette.acid)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(AppPalette.elevatedBase.opacity(0.72), in: .capsule)
                        .overlay { Capsule().stroke(AppPalette.brightStroke.opacity(0.58), lineWidth: 1) }
                }

                Text("Yellow means Keep. Red Delete means selected for Recently Deleted. Tap a photo to preview, change the best result, or adjust cleanup.")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppPalette.secondaryText)
                    .lineSpacing(2)
            }

            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 16) {
                    ForEach(group.tiles) { tile in
                        PhotoReviewTileView(
                            tile: tile,
                            isBestResult: effectiveKeeperID == tile.id,
                            isUserKept: userKeptTileIDs.contains(tile.id),
                            isSelected: selectedTileIDs.contains(tile.id),
                            onPreview: { onPreview(tile) },
                            onToggleSelection: { onToggleSelection(tile) },
                            onUnavailable: onUnavailable
                        )
                        .frame(width: cardWidth)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .contentMargins(.horizontal, 2)
        }
        .padding(17)
        .background(AppPalette.elevatedBase.opacity(0.54), in: .rect(cornerRadius: 30, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(AppPalette.border.opacity(0.56), lineWidth: 1)
        }
        .shadow(color: AppPalette.background.opacity(0.42), radius: 14, y: 8)
    }
}

private struct VideoCleanupGroupView: View {
    let group: VideoCleanupGroup
    @Binding var selectedVideoIDs: Set<String>
    let compressedOriginalIDs: Set<String>
    let compressionLevel: VideoCompressionLevel
    @Binding var previewVideo: VideoCleanupItem?
    let onUnavailable: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            groupHeader

            LazyVStack(spacing: 18) {
                ForEach(Array(group.videos.enumerated()), id: \.element.id) { index, video in
                    VideoCleanupRowView(
                        video: video,
                        positionLabel: "Video \(index + 1) of \(group.videos.count)",
                        isSelected: selectedVideoIDs.contains(video.id),
                        isCompressed: compressedOriginalIDs.contains(video.assetIdentifier),
                        compressedSizeMB: compressedSizeMB(for: video),
                        savingsMB: savingsMB(for: video),
                        estimatedTimeText: VideoCompressionTimeEstimator.estimateRangeText(for: video, level: compressionLevel),
                        onViewDetails: { previewVideo = video },
                        onToggleSelection: { toggle(video) },
                        onUnavailable: onUnavailable
                    )
                }
            }
        }
        .padding(16)
        .background(AppPalette.elevatedBase.opacity(0.54), in: .rect(cornerRadius: 28, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(AppPalette.border.opacity(0.56), lineWidth: 1)
        }
        .shadow(color: AppPalette.background.opacity(0.42), radius: 14, y: 8)
    }

    private var groupHeader: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text(group.title)
                    .font(.system(.title3, weight: .black).width(.condensed))
                    .foregroundStyle(AppPalette.primaryText)
                Text(group.subtitle)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            Text("Manual")
                .font(.caption2.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(AppPalette.actionGradient, in: .capsule)
                .overlay { Capsule().stroke(AppPalette.primaryText.opacity(0.18), lineWidth: 1) }
                .lineLimit(1)
        }
    }

    private func toggle(_ video: VideoCleanupItem) {
        guard !video.isProtected else { return }
        withAnimation(.snappy(duration: 0.18)) {
            if selectedVideoIDs.contains(video.id) {
                selectedVideoIDs.remove(video.id)
            } else {
                selectedVideoIDs.insert(video.id)
            }
        }
    }

    private func compressedSizeMB(for video: VideoCleanupItem) -> Int {
        VideoCompressionService.estimatedCompressedSizeMB(for: video, level: compressionLevel)
    }

    private func savingsMB(for video: VideoCleanupItem) -> Int {
        max(0, video.originalSizeMB - compressedSizeMB(for: video))
    }
}

private struct VideoCleanupRowView: View {
    let video: VideoCleanupItem
    let positionLabel: String
    let isSelected: Bool
    let isCompressed: Bool
    let compressedSizeMB: Int
    let savingsMB: Int
    let estimatedTimeText: String
    let onViewDetails: () -> Void
    let onToggleSelection: () -> Void
    let onUnavailable: (String) -> Void
    @State private var thumbnail: UIImage?
    @State private var requestID: PHImageRequestID?
    @State private var didFailThumbnail: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            videoIdentityHeader

            Button(action: onViewDetails) {
                thumbnailView
            }
            .buttonStyle(PremiumPressButtonStyle())
            .accessibilityLabel("Review video details")

            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 8) {
                        Text(video.displayTitle)
                            .font(.headline.weight(.black))
                            .foregroundStyle(AppPalette.primaryText)
                            .lineLimit(1)
                        if isCompressed {
                            statusPill("Compressed", filled: true)
                        } else if video.isFavorite {
                            statusPill("Favorite", filled: true)
                        }
                    }

                    Text(video.creationTime > Date.distantPast.timeIntervalSince1970 + 1 ? "Recorded: \(video.recordedDateText)" : "Date not available")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineLimit(1)

                    quickStats
                }

                Spacer(minLength: 8)

                selectionButton
            }

            HStack(spacing: 10) {
                Button(action: onViewDetails) {
                    Label("Review", systemImage: "doc.text.magnifyingglass")
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(AppPalette.actionGradient, in: .rect(cornerRadius: 24, style: .continuous))
                        .overlay { RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(AppPalette.primaryText.opacity(0.18), lineWidth: 1) }
                }
                .buttonStyle(PremiumPressButtonStyle())
                .accessibilityLabel("Review \(video.displayTitle) before compressing")

                Text("Est. \(estimatedTimeText)")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                    .lineLimit(2)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 132, alignment: .trailing)
            }
        }
        .padding(15)
        .background(cardBackground, in: .rect(cornerRadius: 28, style: .continuous))
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(isSelected ? AppPalette.acid : AppPalette.border.opacity(0.76))
                .frame(width: 4)
                .padding(.vertical, 18)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(cardStroke, lineWidth: isSelected || isCompressed ? 2 : 1)
        }
        .shadow(color: cardShadow, radius: isSelected || isCompressed ? 16 : 10, y: 8)
        .scaleEffect(isSelected ? 1.006 : 1)
        .animation(.snappy(duration: 0.18), value: isSelected)
        .animation(.snappy(duration: 0.22), value: thumbnail)
        .onAppear(perform: loadThumbnail)
        .onDisappear(perform: cancelThumbnailRequest)
    }

    private var videoIdentityHeader: some View {
        HStack(spacing: 8) {
            Label(positionLabel, systemImage: "play.rectangle.fill")
                .font(.system(size: 10, weight: .black, design: .rounded))
                .foregroundStyle(AppPalette.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(AppPalette.actionGradient, in: .capsule)
                .overlay { Capsule().stroke(AppPalette.primaryText.opacity(0.18), lineWidth: 1) }

            Text(video.fileTypeLabel)
                .font(.caption2.weight(.black))
                .foregroundStyle(AppPalette.secondaryText)
                .lineLimit(1)

            Spacer(minLength: 8)

            Text(video.originalSizeMB.storageFormatted)
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.primaryText)
        }
    }

    private var thumbnailView: some View {
        AppPalette.background.opacity(0.92)
            .frame(maxWidth: .infinity)
            .frame(height: 190)
            .overlay {
                ZStack {
                    LinearGradient(
                        colors: [AppPalette.acid.opacity(0.16), AppPalette.graphite.opacity(0.92), AppPalette.background.opacity(0.88)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    if let thumbnail {
                        Image(uiImage: thumbnail)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .transition(.opacity.combined(with: .scale(scale: 1.02)))
                            .allowsHitTesting(false)
                    } else if didFailThumbnail {
                        unavailableThumbnail
                    } else {
                        loadingThumbnail
                    }
                }
            }
            .clipShape(.rect(cornerRadius: 22, style: .continuous))
            .loadingShimmer(isActive: thumbnail == nil && !didFailThumbnail)
            .overlay(alignment: .center) {
                Image(systemName: "play.fill")
                    .font(.title3.weight(.black))
                    .foregroundStyle(AppPalette.ink)
                    .frame(width: 54, height: 54)
                    .background(AppPalette.actionGradient, in: .circle)
                    .overlay { Circle().stroke(AppPalette.primaryText.opacity(0.20), lineWidth: 1) }
                    .shadow(color: AppPalette.acid.opacity(0.36), radius: 16, y: 7)
            }
            .overlay(alignment: .topLeading) {
                qualityBadge
                    .padding(10)
            }
            .overlay(alignment: .bottomTrailing) {
                Text(video.durationText)
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundStyle(AppPalette.primaryText)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(AppPalette.background.opacity(0.82), in: .capsule)
                    .overlay { Capsule().stroke(AppPalette.primaryText.opacity(0.16), lineWidth: 1) }
                    .padding(10)
            }
            .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(AppPalette.border.opacity(0.58), lineWidth: 1) }
            .contentShape(.rect(cornerRadius: 22, style: .continuous))
    }

    private var quickStats: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 7)], alignment: .leading, spacing: 7) {
            statPill("Original", value: video.originalSizeMB.storageFormatted)
            statPill("Saves", value: savingsMB.storageFormatted)
            statPill("Est. Time", value: estimatedTimeText)
            statPill(video.resolutionLabel, value: video.frameRateLabel)
        }
    }

    private var selectionButton: some View {
        Group {
            if video.isProtected {
                statusPill("Protected", filled: true)
            } else {
                Button(action: onToggleSelection) {
                    Label(isSelected ? "Selected" : "Select", systemImage: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.caption.weight(.black))
                        .foregroundStyle(isSelected ? AppPalette.ink : AppPalette.primaryText)
                        .lineLimit(1)
                        .padding(.horizontal, 11)
                        .frame(height: 40)
                        .background(isSelected ? AppPalette.actionGradient : LinearGradient(colors: [AppPalette.background.opacity(0.74), AppPalette.background.opacity(0.58)], startPoint: .topLeading, endPoint: .bottomTrailing), in: .capsule)
                        .overlay { Capsule().stroke(isSelected ? AppPalette.primaryText.opacity(0.18) : AppPalette.border.opacity(0.62), lineWidth: 1) }
                        .shadow(color: isSelected ? AppPalette.acid.opacity(0.22) : .black.opacity(0.18), radius: 8, y: 4)
                }
                .buttonStyle(PremiumPressButtonStyle())
                .accessibilityLabel(isSelected ? "Deselect video from compression" : "Select video for compression")
            }
        }
    }

    private var qualityBadge: some View {
        Text(primaryQualityBadge)
            .font(.system(size: 11, weight: .black, design: .rounded))
            .foregroundStyle(AppPalette.ink)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(AppPalette.actionGradient, in: .capsule)
            .overlay { Capsule().stroke(AppPalette.primaryText.opacity(0.18), lineWidth: 1) }
            .shadow(color: AppPalette.acid.opacity(0.26), radius: 10, y: 5)
    }

    private var primaryQualityBadge: String {
        if video.badges.contains("Screen Recording") { return "Screen Recording" }
        if video.resolutionLabel.localizedCaseInsensitiveContains("4K") { return "4K" }
        if savingsMB >= 1_000 { return "High Savings" }
        return video.resolutionLabel
    }

    private var cardBackground: LinearGradient {
        if isSelected { return LinearGradient(colors: [AppPalette.acid.opacity(0.16), AppPalette.elevatedBase.opacity(0.96), AppPalette.background.opacity(0.82)], startPoint: .topLeading, endPoint: .bottomTrailing) }
        if isCompressed { return LinearGradient(colors: [AppPalette.acid.opacity(0.10), AppPalette.elevatedBase.opacity(0.92), AppPalette.background.opacity(0.78)], startPoint: .topLeading, endPoint: .bottomTrailing) }
        return LinearGradient(colors: [AppPalette.elevatedBase.opacity(0.84), AppPalette.background.opacity(0.62)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private var cardStroke: Color {
        if isSelected || isCompressed { return AppPalette.acid }
        return AppPalette.border.opacity(0.58)
    }

    private var cardShadow: Color {
        if isSelected || isCompressed { return AppPalette.acid.opacity(0.17) }
        return .black.opacity(0.24)
    }

    private func statPill(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 9, weight: .black, design: .rounded))
                .foregroundStyle(AppPalette.secondaryText)
                .lineLimit(1)
            Text(value)
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(AppPalette.background.opacity(0.58), in: .rect(cornerRadius: 14, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(AppPalette.border.opacity(0.44), lineWidth: 1) }
    }

    private func statusPill(_ title: String, filled: Bool) -> some View {
        Text(title)
            .font(.system(size: 9, weight: .black, design: .rounded))
            .foregroundStyle(filled ? AppPalette.ink : AppPalette.primaryText)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(filled ? AppPalette.actionGradient : LinearGradient(colors: [AppPalette.background.opacity(0.70), AppPalette.background.opacity(0.70)], startPoint: .topLeading, endPoint: .bottomTrailing), in: .capsule)
            .overlay { Capsule().stroke(AppPalette.primaryText.opacity(filled ? 0.18 : 0.10), lineWidth: 1) }
    }

    private var loadingThumbnail: some View {
        VStack(spacing: 8) {
            Image(systemName: "play.rectangle.fill")
                .font(.system(size: 34, weight: .black))
                .foregroundStyle(AppPalette.primaryText.opacity(0.92))
                .shadow(color: AppPalette.acid.opacity(0.28), radius: 9, y: 4)
            Text("Loading preview")
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.secondaryText)
        }
        .allowsHitTesting(false)
    }

    private var unavailableThumbnail: some View {
        VStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title2.weight(.black))
                .foregroundStyle(AppPalette.acid)
            Text("Video unavailable")
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.primaryText)
        }
        .multilineTextAlignment(.center)
        .padding(12)
        .allowsHitTesting(false)
    }

    private func loadThumbnail() {
        guard thumbnail == nil, requestID == nil else { return }

        let fetchResult = PHAsset.fetchAssets(withLocalIdentifiers: [video.assetIdentifier], options: nil)
        guard let asset = fetchResult.firstObject else {
            didFailThumbnail = true
            onUnavailable(video.assetIdentifier)
            return
        }
        guard MediaReviewValidationService.validateVideoAsset(asset).isValid else {
            didFailThumbnail = true
            onUnavailable(video.assetIdentifier)
            return
        }

        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = false
        options.isSynchronous = false

        let scale = UIScreen.main.scale
        let targetSize = CGSize(width: 390 * scale, height: 220 * scale)

        requestID = PhotoLibraryService.thumbnailCachingManager.requestImage(
            for: asset,
            targetSize: targetSize,
            contentMode: .aspectFill,
            options: options
        ) { image, _ in
            Task { @MainActor in
                if let image {
                    thumbnail = image
                    didFailThumbnail = false
                } else {
                    didFailThumbnail = true
                    onUnavailable(video.assetIdentifier)
                }
            }
        }
    }

    private func cancelThumbnailRequest() {
        if let requestID {
            PhotoLibraryService.thumbnailCachingManager.cancelImageRequest(requestID)
            self.requestID = nil
        }
    }
}

private enum PhotoReviewStatePillStyle {
    case keep
    case delete

    var gradient: LinearGradient {
        switch self {
        case .keep:
            return AppPalette.actionGradient
        case .delete:
            return LinearGradient(
                colors: [AppPalette.danger, Color(red: 0.72, green: 0.05, blue: 0.03)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    var shadowColor: Color {
        switch self {
        case .keep:
            return AppPalette.acid.opacity(0.30)
        case .delete:
            return AppPalette.danger.opacity(0.32)
        }
    }
}

private struct PhotoReviewTileView: View {
    let tile: PhotoTile
    let isBestResult: Bool
    let isUserKept: Bool
    let isSelected: Bool
    let onPreview: () -> Void
    let onToggleSelection: (() -> Void)?
    let onUnavailable: (String) -> Void
    @State private var thumbnail: UIImage?
    @State private var requestID: PHImageRequestID?
    @State private var didFailThumbnail: Bool = false
    @State private var statusText: String = "Loading photo"
    @State private var failureTitle: String = "Photo unavailable"
    @State private var failureMessage: String = "Tap to retry"
    @State private var isPermissionFailure: Bool = false
    @State private var readableLocationText: String = "Loading…"

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .topTrailing) {
                Button {
                    if didFailThumbnail {
                        reloadThumbnail()
                    } else {
                        onPreview()
                    }
                } label: {
                    imageCard
                }
                .buttonStyle(PremiumPressButtonStyle())
                .accessibilityLabel(didFailThumbnail ? "Retry loading photo" : "Preview photo before cleanup")

                if !isBestResult && !isUserKept {
                    Button {
                        onToggleSelection?()
                    } label: {
                        selectionControl
                    }
                    .buttonStyle(PremiumPressButtonStyle())
                    .disabled(onToggleSelection == nil || tile.isFavorite || didFailThumbnail)
                    .padding(10)
                    .accessibilityLabel(isSelected ? "Deselect photo from deletion" : "Select photo for deletion")
                }
            }

            metadataBlock
        }
        .scaleEffect(isSelected ? 1.01 : 1)
        .opacity(didFailThumbnail && !isPermissionFailure ? 0.92 : 1)
        .animation(.snappy(duration: 0.18), value: isSelected)
        .animation(.snappy(duration: 0.22), value: thumbnail)
        .onAppear(perform: loadThumbnail)
        .task(id: tile.id) { await resolveReadableLocation() }
        .onDisappear(perform: cancelThumbnailRequest)
        .onChange(of: tile.assetIdentifier) { _, _ in
            resetLoadingState()
            loadThumbnail()
        }
    }

    private var imageCard: some View {
        AppPalette.background.opacity(0.92)
            .aspectRatio(0.78, contentMode: .fit)
            .overlay {
                ZStack {
                    if let thumbnail {
                        Image(uiImage: thumbnail)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .transition(.opacity.combined(with: .scale(scale: 1.02)))
                            .allowsHitTesting(false)
                    } else if didFailThumbnail {
                        unavailableArtwork
                    } else {
                        loadingArtwork
                    }
                }
            }
            .clipShape(.rect(cornerRadius: 26, style: .continuous))
            .loadingShimmer(isActive: thumbnail == nil && !didFailThumbnail)
            .overlay(alignment: .topLeading) {
                if isBestResult {
                    statePill("Best Result", style: .keep)
                        .padding(10)
                }
            }
            .overlay(alignment: .topTrailing) {
                if isBestResult || isUserKept {
                    statePill("Keep", style: .keep)
                        .padding(10)
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .stroke(cardStrokeColor, lineWidth: (isSelected || isBestResult || isUserKept) ? 2 : 1)
            }
            .shadow(color: cardShadowColor, radius: (isSelected || isBestResult || isUserKept) ? 17 : 9, y: 8)
            .contentShape(.rect(cornerRadius: 26, style: .continuous))
    }

    private var selectionControl: some View {
        Group {
            if isSelected {
                statePill("Delete", style: .delete)
            } else {
                Image(systemName: "circle")
                    .font(.title3.weight(.black))
                    .foregroundStyle(AppPalette.primaryText.opacity(0.88))
                    .frame(width: 42, height: 42)
                    .background(AppPalette.background.opacity(0.62), in: .circle)
                    .overlay { Circle().stroke(AppPalette.primaryText.opacity(0.22), lineWidth: 1) }
                    .shadow(color: AppPalette.background.opacity(0.40), radius: 9, y: 5)
            }
        }
    }

    private func statePill(_ title: String, style: PhotoReviewStatePillStyle) -> some View {
        Text(title)
            .font(.system(size: 10, weight: .black, design: .rounded))
            .foregroundStyle(style == .delete ? AppPalette.primaryText : AppPalette.ink)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(style.gradient, in: .capsule)
            .overlay { Capsule().stroke(AppPalette.primaryText.opacity(style == .delete ? 0.18 : 0.24), lineWidth: 1) }
            .shadow(color: style.shadowColor, radius: 9, y: 4)
    }

    private var cardStrokeColor: Color {
        if isSelected { return AppPalette.danger.opacity(0.86) }
        if isBestResult || isUserKept { return AppPalette.acid }
        return AppPalette.border.opacity(0.62)
    }

    private var cardShadowColor: Color {
        if isSelected { return AppPalette.danger.opacity(0.24) }
        if isBestResult || isUserKept { return AppPalette.acid.opacity(0.24) }
        return AppPalette.background.opacity(0.48)
    }

    private var metadataBlock: some View {
        VStack(alignment: .leading, spacing: 7) {
            if !metadataBadges.isEmpty {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) {
                        ForEach(metadataBadges.prefix(3), id: \.self) { badge in
                            metadataBadge(badge)
                        }
                    }
                    HStack(spacing: 6) {
                        ForEach(metadataBadges.prefix(2), id: \.self) { badge in
                            metadataBadge(badge)
                        }
                    }
                }
            }

            HStack(spacing: 7) {
                Label(tile.estimatedSizeMB.storageFormatted, systemImage: "externaldrive.fill")
                if let dateText {
                    Text("•")
                    Text(dateText)
                }
                if shouldShowLocationInCard {
                    Text("•")
                    Text(readableLocationText)
                }
            }
            .font(.caption2.weight(.black))
            .foregroundStyle(AppPalette.secondaryText)
            .lineLimit(1)
        }
        .padding(.horizontal, 2)
    }

    private func metadataBadge(_ badge: String) -> some View {
        Text(badge)
            .font(.system(size: 9, weight: .black, design: .rounded))
            .foregroundStyle(AppPalette.primaryText)
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(AppPalette.background.opacity(0.72), in: .capsule)
            .overlay { Capsule().stroke(AppPalette.border.opacity(0.48), lineWidth: 1) }
    }

    private var metadataBadges: [String] {
        var badges: [String] = []
        if tile.isFavorite { badges.append("Favorite") }
        if tile.isEdited { badges.append("Edited") }
        if tile.isScreenshot { badges.append("Screenshot") }
        if tile.isLowerQuality { badges.append("Lower Quality") }
        if let primaryBadge = tile.primaryBadge, !isBestResult, !primaryBadge.localizedCaseInsensitiveContains("selected") {
            badges.append(primaryBadge)
        }
        return Array(NSOrderedSet(array: badges).compactMap { $0 as? String }.prefix(3))
    }

    private var dateText: String? {
        guard tile.creationTime > 0 else { return nil }
        return Date(timeIntervalSince1970: tile.creationTime).formatted(.dateTime.month(.abbreviated).day().year())
    }

    private var shouldShowLocationInCard: Bool {
        tile.hasLocation || readableLocationText == "Unknown location"
    }

    private func resolveReadableLocation() async {
        guard tile.hasLocation else {
            readableLocationText = "Not available"
            return
        }
        readableLocationText = "Loading…"
        if let readableLocation = await MediaLocationService.resolveLocation(latitude: tile.locationLatitude, longitude: tile.locationLongitude) {
            readableLocationText = readableLocation.shortName
        } else {
            readableLocationText = "Unknown location"
        }
    }

    private var loadingArtwork: some View {
        ZStack {
            LinearGradient(
                colors: [AppPalette.acid.opacity(0.14), AppPalette.graphite.opacity(0.92), AppPalette.background.opacity(0.90)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            VStack(spacing: 8) {
                Image(systemName: "photo")
                    .font(.system(size: 28, weight: .black))
                    .foregroundStyle(AppPalette.acid.opacity(0.80))
                Text(statusText)
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundStyle(AppPalette.secondaryText)
            }
            .allowsHitTesting(false)
        }
    }

    private var unavailableArtwork: some View {
        ZStack {
            LinearGradient(
                colors: [AppPalette.elevatedBase.opacity(0.94), AppPalette.background.opacity(0.92)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            VStack(spacing: 8) {
                Image(systemName: isPermissionFailure ? "exclamationmark.lock.fill" : "icloud.and.arrow.down")
                    .font(.system(size: 28, weight: .black))
                    .foregroundStyle(AppPalette.acid)
                Text(failureTitle)
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundStyle(AppPalette.primaryText)
                Text(failureMessage)
                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppPalette.secondaryText)
            }
            .multilineTextAlignment(.center)
            .padding(8)
            .allowsHitTesting(false)
        }
    }

    private var stableAssetIdentifier: String? {
        tile.assetIdentifier ?? (tile.id.contains("/") ? tile.id : nil)
    }

    private func reloadThumbnail() {
        resetLoadingState()
        statusText = "Reloading photo…"
        loadThumbnail()
    }

    private func resetLoadingState() {
        cancelThumbnailRequest()
        thumbnail = nil
        didFailThumbnail = false
        statusText = "Loading photo"
        failureTitle = "Photo unavailable"
        failureMessage = "Tap to retry"
        isPermissionFailure = false
    }

    private func loadThumbnail() {
        guard thumbnail == nil, requestID == nil else { return }
        guard let assetIdentifier = stableAssetIdentifier else {
            showUnavailable(title: "Photo unavailable", message: "Stable asset ID missing. Tap to retry.", permissionRelated: false)
            return
        }

        let access = PhotoLibraryService.currentAccess()
        guard access.canRead else {
            showUnavailable(title: "Photo Access Needed", message: "Update photo access to view this item.", permissionRelated: true)
            return
        }

        guard let asset = PhotoLibraryService.imageAsset(withLocalIdentifier: assetIdentifier) else {
            let title = access == .limited ? "Photo access limited" : "Photo unavailable"
            let message = access == .limited ? "Update photo access to view this item." : "Tap to retry"
            showUnavailable(title: title, message: message, permissionRelated: access == .limited)
            onUnavailable(assetIdentifier)
            return
        }

        guard MediaReviewValidationService.validatePhotoAsset(asset).isValid else {
            showUnavailable(title: "Photo unavailable", message: "This item is not available locally.", permissionRelated: false)
            onUnavailable(assetIdentifier)
            return
        }

        requestThumbnail(for: asset, attempt: 0)
    }

    private func requestThumbnail(for asset: PHAsset, attempt: Int) {
        let options = PHImageRequestOptions()
        options.deliveryMode = attempt >= 2 ? .highQualityFormat : .opportunistic
        options.resizeMode = attempt >= 2 ? .exact : .fast
        options.isNetworkAccessAllowed = false
        options.isSynchronous = false

        let scale = UIScreen.main.scale
        let widths: [CGFloat] = [380, 260, 156]
        let heights: [CGFloat] = [488, 334, 200]
        let boundedAttempt = min(attempt, widths.count - 1)
        let targetSize = CGSize(width: widths[boundedAttempt] * scale, height: heights[boundedAttempt] * scale)
        statusText = attempt == 0 ? statusText : "Reloading photo…"

        requestID = PhotoLibraryService.thumbnailCachingManager.requestImage(
            for: asset,
            targetSize: targetSize,
            contentMode: .aspectFill,
            options: options
        ) { image, info in
            let cancelled = (info?[PHImageCancelledKey] as? Bool) == true
            let degraded = (info?[PHImageResultIsDegradedKey] as? Bool) == true
            let inCloud = (info?[PHImageResultIsInCloudKey] as? Bool) == true
            let error = info?[PHImageErrorKey] as? Error

            Task { @MainActor in
                guard !cancelled else { return }
                if inCloud && image == nil {
                    statusText = "Loading from iCloud…"
                }
                if let image {
                    thumbnail = image
                    didFailThumbnail = false
                    if !degraded { requestID = nil }
                    return
                }
                guard !degraded, thumbnail == nil else { return }
                requestID = nil
                if attempt < 2 {
                    requestThumbnail(for: asset, attempt: attempt + 1)
                } else if inCloud {
                    showUnavailable(title: "Photo unavailable", message: "This item is not stored locally on this device.", permissionRelated: false)
                    if let assetIdentifier = stableAssetIdentifier { onUnavailable(assetIdentifier) }
                } else {
                    let message = error == nil ? "Could not load this item." : "Could not load this item."
                    showUnavailable(title: "Photo unavailable", message: message, permissionRelated: false)
                    if let assetIdentifier = stableAssetIdentifier { onUnavailable(assetIdentifier) }
                }
            }
        }
    }

    private func showUnavailable(title: String, message: String, permissionRelated: Bool) {
        failureTitle = title
        failureMessage = message
        isPermissionFailure = permissionRelated
        didFailThumbnail = true
        requestID = nil
    }

    private func cancelThumbnailRequest() {
        if let requestID {
            PhotoLibraryService.thumbnailCachingManager.cancelImageRequest(requestID)
            self.requestID = nil
        }
    }
}

private struct PhotoPreviewContext: Identifiable, Hashable {
    let tile: PhotoTile
    let groupID: String?
    let groupTitle: String?
    let groupTileIDs: [String]
    let isBestResult: Bool
    let isUserKept: Bool
    let canMakeBestResult: Bool
    let wouldDeleteEveryPhotoIfBestDeleted: Bool

    var id: String {
        [groupID ?? "single", tile.id, isBestResult ? "best" : "review", isUserKept ? "keep" : "open"].joined(separator: ":")
    }
}

private struct PhotoPreviewSheetView: View {
    let context: PhotoPreviewContext
    let sectionLabel: String
    let isSelected: Bool
    let onKeepPhoto: () -> Void
    let onSelectForDeletion: () -> Void
    let onMakeBestResult: () -> Void
    let onRequestDeleteBestResult: () -> Void
    let onUnavailable: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var image: UIImage?
    @State private var requestID: PHImageRequestID?
    @State private var didFail: Bool = false
    @State private var dateText: String = "Not available"
    @State private var loadingText: String = "Loading full photo"
    @State private var failureTitle: String = "Photo unavailable"
    @State private var failureMessage: String = "Tap to retry"
    @State private var isPermissionFailure: Bool = false
    @State private var isShowingBestResultDeleteConfirmation: Bool = false
    @State private var readableLocationText: String = "Loading…"
    @State private var rawCoordinatesText: String?

    private var tile: PhotoTile { context.tile }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [AppPalette.secondaryBackground, AppPalette.background, .black],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 18) {
                    previewImage

                    VStack(alignment: .leading, spacing: 14) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(sectionLabel)
                                    .font(.system(.title2, weight: .black).width(.compressed))
                                    .foregroundStyle(AppPalette.primaryText)
                                Text(previewStateLabel)
                                    .font(.subheadline.weight(.black))
                                    .foregroundStyle(context.isBestResult || context.isUserKept ? AppPalette.acid : (isSelected ? AppPalette.danger : AppPalette.secondaryText))
                            }
                            Spacer()
                            Button("Close") { dismiss() }
                                .font(.headline.weight(.black))
                                .foregroundStyle(AppPalette.acid)
                        }

                        VStack(alignment: .leading, spacing: 9) {
                            metadataLine("Current state", value: previewStateLabel)
                            metadataLine("Quality score", value: "\(tile.qualityScore)")
                            if let confidenceLabel = tile.confidenceLabel { metadataLine("Confidence", value: confidenceLabel) }
                            metadataLine("Estimated size", value: tile.estimatedSizeMB.storageFormatted)
                            metadataLine("Recorded", value: dateText)
                            metadataLine("Location", value: readableLocationText)
                            if let rawCoordinatesText { metadataLine("GPS coordinates", value: rawCoordinatesText) }
                            if let groupTitle = context.groupTitle { metadataLine("Group", value: groupTitle) }
                            if tile.isFavorite { metadataLine("Protection", value: "Favorite — Keep") }
                        }

                        previewActionButtons
                    }
                    .padding(18)
                    .memoryCard(cornerRadius: 28)
                }
                .padding(20)
            }
        }
        .task { loadImage() }
        .task(id: tile.id) { await resolveReadableLocation() }
        .onDisappear(perform: cancelRequest)
        .confirmationDialog(
            "Delete Recommended Best Result?",
            isPresented: $isShowingBestResultDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete This Photo", role: .destructive) {
                onRequestDeleteBestResult()
                dismiss()
            }
            Button("Keep One Photo", role: .cancel) {}
        } message: {
            Text(bestResultDeleteWarning)
        }
    }

    private var previewStateLabel: String {
        if context.isBestResult { return "Best Result • Keep" }
        if context.isUserKept { return "Keep" }
        if isSelected { return "Selected for deletion" }
        if tile.isFavorite { return "Favorite • Keep" }
        return "Needs review"
    }

    private var bestResultDeleteWarning: String {
        if context.wouldDeleteEveryPhotoIfBestDeleted {
            return "This is the photo Memory Cleaner AI recommended keeping. You are about to select every photo in this group for deletion. Are you sure you do not want to keep any photo from this group?"
        }
        return "This is the photo Memory Cleaner AI recommended keeping. You can still delete it, but make sure another copy or similar photo is selected to keep before continuing."
    }

    private var previewActionButtons: some View {
        VStack(spacing: 10) {
            Button {
                onKeepPhoto()
                dismiss()
            } label: {
                Label("Keep This Photo", systemImage: "checkmark.shield.fill")
                    .font(.headline.weight(.black))
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .foregroundStyle(AppPalette.ink)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 27, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 27, style: .continuous).stroke(AppPalette.primaryText.opacity(0.20), lineWidth: 1) }
                    .shadow(color: AppPalette.acid.opacity(0.22), radius: 14, y: 8)
            }
            .buttonStyle(PremiumPressButtonStyle())

            if context.canMakeBestResult {
                Button {
                    onMakeBestResult()
                    dismiss()
                } label: {
                    Label("Make Best Result / Keep This One", systemImage: "sparkles")
                        .font(.headline.weight(.black))
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .foregroundStyle(AppPalette.primaryText)
                        .background(AppPalette.elevatedBase.opacity(0.74), in: .rect(cornerRadius: 27, style: .continuous))
                        .overlay { RoundedRectangle(cornerRadius: 27, style: .continuous).stroke(AppPalette.acid.opacity(0.42), lineWidth: 1) }
                }
                .buttonStyle(PremiumPressButtonStyle())
            }

            if !tile.isFavorite {
                Button(role: .destructive) {
                    if context.isBestResult {
                        isShowingBestResultDeleteConfirmation = true
                    } else {
                        onSelectForDeletion()
                        dismiss()
                    }
                } label: {
                    Label(context.isBestResult || isSelected ? "Delete This Photo" : "Select for Deletion", systemImage: "trash.fill")
                        .font(.headline.weight(.black))
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .foregroundStyle(AppPalette.primaryText)
                        .background(LinearGradient(colors: [AppPalette.danger, Color(red: 0.72, green: 0.05, blue: 0.03)], startPoint: .topLeading, endPoint: .bottomTrailing), in: .rect(cornerRadius: 27, style: .continuous))
                        .overlay { RoundedRectangle(cornerRadius: 27, style: .continuous).stroke(AppPalette.primaryText.opacity(0.16), lineWidth: 1) }
                        .shadow(color: AppPalette.danger.opacity(0.20), radius: 14, y: 8)
                }
                .buttonStyle(PremiumPressButtonStyle())
                .disabled(didFail)
                .opacity(didFail ? 0.48 : 1)
            }

            Button("Cancel") { dismiss() }
                .font(.footnote.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(minHeight: 44)
        }
    }

    private var previewImage: some View {
        Color.black.opacity(0.72)
            .frame(maxWidth: .infinity)
            .frame(height: 470)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .allowsHitTesting(false)
                } else if didFail {
                    VStack(spacing: 12) {
                        Image(systemName: isPermissionFailure ? "exclamationmark.lock.fill" : "icloud.and.arrow.down")
                            .font(.system(size: 42, weight: .black))
                            .foregroundStyle(AppPalette.acid)
                        Text(failureTitle)
                            .font(.headline.weight(.black))
                            .foregroundStyle(AppPalette.primaryText)
                        Text(failureMessage)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppPalette.secondaryText)
                            .multilineTextAlignment(.center)
                        Button(isPermissionFailure ? "Update Photo Access" : "Tap to reload") {
                            if isPermissionFailure {
                                openPhotoSettings()
                            } else {
                                reloadImage()
                            }
                        }
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.acid)
                        .frame(minHeight: 44)
                    }
                    .padding(18)
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "photo")
                            .font(.system(size: 42, weight: .black))
                            .foregroundStyle(AppPalette.acid)
                        Text(loadingText)
                            .font(.headline.weight(.black))
                            .foregroundStyle(AppPalette.primaryText)
                    }
                }
            }
            .clipShape(.rect(cornerRadius: 30, style: .continuous))
            .loadingShimmer(isActive: image == nil && !didFail)
            .overlay { RoundedRectangle(cornerRadius: 30, style: .continuous).stroke(AppPalette.border.opacity(0.62), lineWidth: 1) }
    }

    private func metadataLine(_ label: String, value: String) -> some View {
        HStack(alignment: .top) {
            Text(label)
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.secondaryText)
            Spacer(minLength: 14)
            Text(value.isEmpty ? "Not available" : value)
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.primaryText)
                .multilineTextAlignment(.trailing)
        }
    }

    private var stableAssetIdentifier: String? {
        tile.assetIdentifier ?? (tile.id.contains("/") ? tile.id : nil)
    }

    private func resolveReadableLocation() async {
        guard tile.hasLocation else {
            readableLocationText = "Not available"
            rawCoordinatesText = nil
            return
        }
        readableLocationText = "Loading…"
        rawCoordinatesText = nil
        if let readableLocation = await MediaLocationService.resolveLocation(latitude: tile.locationLatitude, longitude: tile.locationLongitude) {
            readableLocationText = readableLocation.displayName
            rawCoordinatesText = readableLocation.rawCoordinatesText
        } else {
            readableLocationText = "Unknown location"
            rawCoordinatesText = MediaLocationService.rawCoordinatesText(latitude: tile.locationLatitude, longitude: tile.locationLongitude)
        }
    }

    private func reloadImage() {
        cancelRequest()
        image = nil
        didFail = false
        loadingText = "Reloading photo…"
        failureTitle = "Photo unavailable"
        failureMessage = "Tap to retry"
        isPermissionFailure = false
        loadImage()
    }

    private func loadImage() {
        guard requestID == nil else { return }
        guard let assetIdentifier = stableAssetIdentifier else {
            showFailure(title: "Photo unavailable", message: "Stable asset ID missing. Tap to retry.", permissionRelated: false)
            return
        }

        let access = PhotoLibraryService.currentAccess()
        guard access.canRead else {
            showFailure(title: "Photo Access Needed", message: "Update photo access to view this item.", permissionRelated: true)
            return
        }

        guard let asset = PhotoLibraryService.imageAsset(withLocalIdentifier: assetIdentifier) else {
            let title = access == .limited ? "Photo access limited" : "Photo unavailable"
            let message = access == .limited ? "Update photo access to view this item." : "Tap to retry"
            showFailure(title: title, message: message, permissionRelated: access == .limited)
            onUnavailable(assetIdentifier)
            return
        }

        guard MediaReviewValidationService.validatePhotoAsset(asset).isValid else {
            showFailure(title: "Photo unavailable", message: "This item is not available locally.", permissionRelated: false)
            onUnavailable(assetIdentifier)
            return
        }

        if let creationDate = asset.creationDate {
            dateText = creationDate.formatted(.dateTime.month(.abbreviated).day().year().hour().minute())
        }
        requestPreviewImage(for: asset, attempt: 0)
    }

    private func requestPreviewImage(for asset: PHAsset, attempt: Int) {
        let options = PHImageRequestOptions()
        options.deliveryMode = attempt == 0 ? .highQualityFormat : .opportunistic
        options.resizeMode = attempt == 0 ? .exact : .fast
        options.isNetworkAccessAllowed = false
        options.isSynchronous = false
        let scale = UIScreen.main.scale
        let targetSizes = [
            CGSize(width: 900 * scale, height: 1200 * scale),
            CGSize(width: 520 * scale, height: 700 * scale),
            CGSize(width: 260 * scale, height: 350 * scale)
        ]
        let targetSize = targetSizes[min(attempt, targetSizes.count - 1)]
        loadingText = attempt == 0 ? loadingText : "Loading thumbnail fallback…"

        requestID = PHImageManager.default().requestImage(for: asset, targetSize: targetSize, contentMode: .aspectFit, options: options) { result, info in
            let cancelled = (info?[PHImageCancelledKey] as? Bool) == true
            let degraded = (info?[PHImageResultIsDegradedKey] as? Bool) == true
            let inCloud = (info?[PHImageResultIsInCloudKey] as? Bool) == true
            let error = info?[PHImageErrorKey] as? Error

            Task { @MainActor in
                guard !cancelled else { return }
                if inCloud && result == nil {
                    loadingText = "Loading from iCloud…"
                }
                if let result {
                    image = result
                    didFail = false
                    if !degraded { requestID = nil }
                    return
                }
                guard !degraded, image == nil else { return }
                requestID = nil
                if attempt < 2 {
                    requestPreviewImage(for: asset, attempt: attempt + 1)
                } else if inCloud {
                    showFailure(title: "Photo unavailable", message: "This item is not stored locally on this device.", permissionRelated: false)
                    if let assetIdentifier = stableAssetIdentifier { onUnavailable(assetIdentifier) }
                } else {
                    let message = error == nil ? "Could not load this item." : "Could not load this item."
                    showFailure(title: "Photo unavailable", message: message, permissionRelated: false)
                    if let assetIdentifier = stableAssetIdentifier { onUnavailable(assetIdentifier) }
                }
            }
        }
    }

    private func showFailure(title: String, message: String, permissionRelated: Bool) {
        failureTitle = title
        failureMessage = message
        isPermissionFailure = permissionRelated
        didFail = true
        requestID = nil
    }

    private func openPhotoSettings() {
        guard let settingsURL = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(settingsURL)
    }

    private func cancelRequest() {
        if let requestID {
            PHImageManager.default().cancelImageRequest(requestID)
            self.requestID = nil
        }
    }
}

private struct VideoDetailsView: View {
    let video: VideoCleanupItem
    let viewModel: CleanerViewModel
    let isSelected: Bool
    let initialCompressionLevel: VideoCompressionLevel
    let onClose: () -> Void
    let onToggleSelection: () -> Void
    let onCompressionSaved: (SavedCompressedVideoResult, Bool) -> Void
    let onUnavailable: (String) -> Void
    @State private var compressionLevel: VideoCompressionLevel
    @State private var player: AVPlayer?
    @State private var requestID: PHImageRequestID?
    @State private var didFail: Bool = false
    @State private var readableLocationText: String = "Loading…"
    @State private var rawCoordinatesText: String?
    @State private var isShowingCompressionConfirm: Bool = false
    @State private var isCompressing: Bool = false
    @State private var compressionProgress: VideoCompressionProgress?
    @State private var compressionStartedAt: Date?
    @State private var compressionErrorMessage: String?
    @State private var compressionResult: SavedCompressedVideoResult?
    @State private var isShowingMoveOriginalWarning: Bool = false
    @State private var originalMoveErrorMessage: String?

    init(
        video: VideoCleanupItem,
        viewModel: CleanerViewModel,
        isSelected: Bool,
        initialCompressionLevel: VideoCompressionLevel,
        onClose: @escaping () -> Void,
        onToggleSelection: @escaping () -> Void,
        onCompressionSaved: @escaping (SavedCompressedVideoResult, Bool) -> Void,
        onUnavailable: @escaping (String) -> Void
    ) {
        self.video = video
        self.viewModel = viewModel
        self.isSelected = isSelected
        self.initialCompressionLevel = initialCompressionLevel
        self.onClose = onClose
        self.onToggleSelection = onToggleSelection
        self.onCompressionSaved = onCompressionSaved
        self.onUnavailable = onUnavailable
        _compressionLevel = State(initialValue: initialCompressionLevel)
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [AppPalette.secondaryBackground, AppPalette.background, .black], startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                fixedHeader

                ScrollView {
                    VStack(spacing: 18) {
                        videoPlayerCard
                        metadataCard
                        compressionPreviewCard
                        actionCard
                        safetyCard
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 14)
                    .padding(.bottom, 32)
                }
                .scrollIndicators(.hidden)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task { loadPlayer() }
        .task(id: video.id) { await resolveReadableLocation() }
        .onDisappear {
            player?.pause()
            cancelRequest()
            CompressionWakeLock.release("single-compression-\(video.id)")
        }
        .sheet(isPresented: $isShowingCompressionConfirm) {
            SingleVideoCompressionConfirmSheet(
                video: video,
                compressionLevel: compressionLevel,
                compressedSizeMB: compressedSizeMB,
                compressedResolution: compressedResolution,
                savingsMB: savingsMB,
                isCompressing: isCompressing,
                progress: compressionProgress,
                estimatedTimeText: VideoCompressionTimeEstimator.estimateRangeText(for: video, level: compressionLevel),
                timeRemainingText: VideoCompressionTimeEstimator.remainingText(
                    startedAt: compressionStartedAt,
                    progressFraction: compressionProgress?.clampedFraction ?? 0,
                    fallbackTotalSeconds: VideoCompressionTimeEstimator.estimatedSeconds(for: video, level: compressionLevel)
                ),
                onCancel: { isShowingCompressionConfirm = false },
                onConfirm: { compressSingleVideo() }
            )
            .presentationDetents([.large])
            .presentationContentInteraction(.scrolls)
        }
        .sheet(item: $compressionResult) { result in
            SingleVideoCompressionSuccessSheet(
                result: result,
                onOpenPhotos: openPhotosApp,
                onMoveOriginal: { isShowingMoveOriginalWarning = true },
                onDone: { compressionResult = nil }
            )
            .presentationDetents([.large])
            .presentationContentInteraction(.scrolls)
        }
        .alert("Move Original to Recently Deleted?", isPresented: $isShowingMoveOriginalWarning) {
            Button("Cancel", role: .cancel) { }
            Button("Move Original to Recently Deleted", role: .destructive) {
                moveOriginalToRecentlyDeleted()
            }
        } message: {
            Text("You are about to move the original high-quality video to Apple Photos > Recently Deleted. The compressed copy will remain. If you later empty Recently Deleted, the original quality cannot be restored.")
        }
        .alert("Compression Failed", isPresented: Binding(get: { compressionErrorMessage != nil }, set: { if !$0 { compressionErrorMessage = nil } })) {
            Button("OK", role: .cancel) { compressionErrorMessage = nil }
        } message: {
            Text(compressionErrorMessage ?? "Please try again.")
        }
        .alert("Original Not Moved", isPresented: Binding(get: { originalMoveErrorMessage != nil }, set: { if !$0 { originalMoveErrorMessage = nil } })) {
            Button("OK", role: .cancel) { originalMoveErrorMessage = nil }
        } message: {
            Text(originalMoveErrorMessage ?? "Please try again.")
        }
        .tint(AppPalette.acid)
    }

    private var fixedHeader: some View {
        HStack(spacing: 10) {
            Button(action: onClose) {
                Image(systemName: "chevron.left")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                    .frame(width: 46, height: 46)
                    .premiumGlassControl(cornerRadius: 23)
            }
            .buttonStyle(PremiumPressButtonStyle())
            .accessibilityLabel("Back to Large Videos")

            AppLogoHomeButton(action: {
                withAnimation(.snappy(duration: 0.22)) {
                    viewModel.goToCleanHome()
                    onClose()
                }
            }, size: 42, cornerRadius: 15)

            VStack(alignment: .leading, spacing: 3) {
                Text("Video Details")
                    .font(.system(.title2, weight: .black).width(.compressed))
                    .foregroundStyle(AppPalette.primaryText)
                    .lineLimit(1)
                Text(video.displayTitle)
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineLimit(1)
            }

            Spacer()
        }
        .padding(14)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(AppPalette.acid.opacity(0.16))
                .frame(width: 150, height: 150)
                .blur(radius: 32)
                .offset(x: 66, y: -76)
        }
        .memoryCard(cornerRadius: 28)
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background {
            LinearGradient(colors: [AppPalette.void.opacity(0.96), AppPalette.background.opacity(0.78), .clear], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .top)
        }
    }

    private var videoPlayerCard: some View {
        Color.black.opacity(0.76)
            .frame(maxWidth: .infinity)
            .frame(height: 360)
            .overlay {
                if let player {
                    VideoPlayer(player: player)
                        .clipShape(.rect(cornerRadius: 30, style: .continuous))
                } else if didFail {
                    VStack(spacing: 12) {
                        Image(systemName: "video.badge.exclamationmark")
                            .font(.system(size: 42, weight: .black))
                            .foregroundStyle(AppPalette.acid)
                        Text("Video unavailable")
                            .font(.headline.weight(.black))
                            .foregroundStyle(AppPalette.primaryText)
                        Button("Tap to reload") {
                            didFail = false
                            loadPlayer()
                        }
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.acid)
                    }
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "play.rectangle.fill")
                            .font(.system(size: 42, weight: .black))
                            .foregroundStyle(AppPalette.acid)
                        Text("Loading video preview")
                            .font(.headline.weight(.black))
                            .foregroundStyle(AppPalette.primaryText)
                    }
                }
            }
            .clipShape(.rect(cornerRadius: 30, style: .continuous))
            .loadingShimmer(isActive: player == nil && !didFail)
            .overlay(alignment: .bottomTrailing) {
                Text(video.durationText)
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(AppPalette.background.opacity(0.82), in: .capsule)
                    .padding(12)
            }
            .overlay { RoundedRectangle(cornerRadius: 30, style: .continuous).stroke(AppPalette.border.opacity(0.62), lineWidth: 1) }
    }

    private var metadataCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("Video Metadata", icon: "info.circle.fill")
            metadataLine("Date recorded", value: video.recordedDateText)
            metadataLine("Time recorded", value: video.recordedTimeText)
            metadataLine("Location", value: readableLocationText)
            metadataLine("Duration", value: video.durationText)
            metadataLine("Original file size", value: video.originalSizeMB.storageFormatted)
            metadataLine("Resolution", value: video.resolutionLabel)
            metadataLine("Frame rate", value: video.frameRateLabel)
            metadataLine("File type", value: video.fileTypeLabel)
            metadataLine("Edited", value: video.badges.contains("Edited") ? "Yes" : "Not available")
            metadataLine("Favorite", value: video.isFavorite ? "Yes" : "No")
            if let rawCoordinatesText { metadataLine("GPS coordinates", value: rawCoordinatesText) }
        }
        .padding(18)
        .memoryCard(cornerRadius: 28)
    }

    private var compressionPreviewCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("Compression Preview", icon: "arrow.down.forward.video.fill")

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 118), spacing: 10)], spacing: 10) {
                SafetyMetricView(title: "Original", value: video.originalSizeMB.storageFormatted)
                SafetyMetricView(title: "Compressed", value: compressedSizeMB.storageFormatted)
                SafetyMetricView(title: "Savings", value: savingsMB.storageFormatted)
                SafetyMetricView(title: "Est. Time", value: VideoCompressionTimeEstimator.estimateRangeText(for: video, level: compressionLevel))
                SafetyMetricView(title: "Reduction", value: reductionText)
            }

            VStack(spacing: 8) {
                ForEach(VideoCompressionLevel.allCases, id: \.self) { level in
                    Button {
                        withAnimation(.snappy(duration: 0.18)) { compressionLevel = level }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: compressionLevel == level ? "checkmark.circle.fill" : "circle")
                                .font(.headline.weight(.black))
                                .foregroundStyle(compressionLevel == level ? AppPalette.acid : AppPalette.secondaryText)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(level.rawValue)
                                    .font(.caption.weight(.black))
                                    .foregroundStyle(AppPalette.primaryText)
                                Text("Target: \(VideoCompressionService.compressedResolution(for: video, level: level)) • approx \(VideoCompressionService.estimatedCompressedSizeMB(for: video, level: level).storageFormatted) • \(VideoCompressionTimeEstimator.estimateRangeText(for: video, level: level))")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(AppPalette.mutedText)
                            }
                            Spacer()
                        }
                        .padding(13)
                        .background(compressionLevel == level ? AppPalette.acid.opacity(0.12) : AppPalette.background.opacity(0.42), in: .rect(cornerRadius: 20, style: .continuous))
                        .overlay { RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(compressionLevel == level ? AppPalette.acid : AppPalette.border.opacity(0.52), lineWidth: compressionLevel == level ? 2 : 1) }
                    }
                    .buttonStyle(PremiumPressButtonStyle())
                }
            }
        }
        .padding(18)
        .memoryCard(cornerRadius: 28)
    }

    private var actionCard: some View {
        VStack(spacing: 10) {
            Button {
                isShowingCompressionConfirm = true
            } label: {
                Label("Compress This Video", systemImage: "arrow.down.forward.video.fill")
                    .font(.headline.weight(.black))
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .foregroundStyle(AppPalette.ink)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 28, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(AppPalette.primaryText.opacity(0.20), lineWidth: 1) }
                    .shadow(color: AppPalette.acid.opacity(0.26), radius: 18, y: 10)
            }
            .buttonStyle(PremiumPressButtonStyle())
            .disabled(isCompressing || video.isProtected)
            .opacity((isCompressing || video.isProtected) ? 0.48 : 1)

            Button(action: onToggleSelection) {
                Label(isSelected ? "Deselect from Batch" : "Select for Batch Compression", systemImage: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.headline.weight(.black))
                    .foregroundStyle(isSelected ? AppPalette.ink : AppPalette.primaryText)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(isSelected ? AppPalette.actionGradient : LinearGradient(colors: [AppPalette.elevatedBase, AppPalette.cardBase], startPoint: .topLeading, endPoint: .bottomTrailing), in: .rect(cornerRadius: 26, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(isSelected ? AppPalette.primaryText.opacity(0.20) : AppPalette.border.opacity(0.70), lineWidth: 1) }
            }
            .buttonStyle(PremiumPressButtonStyle())
            .disabled(video.isProtected)

            Button("Keep Original") { onClose() }
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .premiumGlassControl(cornerRadius: 25)
        }
        .padding(16)
        .memoryCard(cornerRadius: 28)
    }

    private var safetyCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "checkmark.shield.fill")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 44, height: 44)
                .background(AppPalette.actionGradient, in: .circle)
            Text("Compression saves a smaller copy to Photos first. The original is never deleted automatically. If you later move the original to Recently Deleted and empty it, original quality cannot be recreated from the compressed copy.")
                .font(.caption.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .lineSpacing(2)
        }
        .padding(16)
        .memoryCard(cornerRadius: 24)
    }

    private var compressedSizeMB: Int { VideoCompressionService.estimatedCompressedSizeMB(for: video, level: compressionLevel) }
    private var savingsMB: Int { max(0, video.originalSizeMB - compressedSizeMB) }
    private var compressedResolution: String { VideoCompressionService.compressedResolution(for: video, level: compressionLevel) }
    private var reductionText: String {
        guard video.originalSizeMB > 0 else { return "0%" }
        return (Double(savingsMB) / Double(video.originalSizeMB)).formatted(.percent.precision(.fractionLength(0)))
    }

    private func sectionTitle(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.headline.weight(.black))
            .foregroundStyle(AppPalette.primaryText)
    }

    private func metadataLine(_ label: String, value: String) -> some View {
        HStack(alignment: .top) {
            Text(label)
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.secondaryText)
            Spacer(minLength: 14)
            Text(value.isEmpty ? "Not available" : value)
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.primaryText)
                .multilineTextAlignment(.trailing)
        }
    }

    private func compressSingleVideo() {
        guard !isCompressing else { return }
        let level = compressionLevel
        let startedAt = Date()
        isCompressing = true
        compressionStartedAt = startedAt
        CompressionWakeLock.acquire("single-compression-\(video.id)")
        compressionProgress = VideoCompressionProgress(stage: .preparingVideo, fraction: 0.0, isEstimated: false)
        compressionErrorMessage = nil
        Task {
            do {
                let result = try await VideoCompressionService.compressAndSave(video: video, level: level) { progress in
                    await MainActor.run {
                        compressionProgress = progress
                    }
                }
                onCompressionSaved(result, false)
                isCompressing = false
                compressionStartedAt = nil
                CompressionWakeLock.release("single-compression-\(video.id)")
                compressionProgress = nil
                isShowingCompressionConfirm = false
                compressionResult = result
            } catch {
                isCompressing = false
                compressionStartedAt = nil
                CompressionWakeLock.release("single-compression-\(video.id)")
                compressionProgress = nil
                compressionErrorMessage = error.localizedDescription
            }
        }
    }

    private func moveOriginalToRecentlyDeleted() {
        Task {
            do {
                try await VideoCompressionService.moveOriginalToRecentlyDeleted(video: video)
                viewModel.markCompressedOriginalMovedToRecentlyDeleted(originalAssetIdentifier: video.assetIdentifier)
                viewModel.applyDeletedMediaAssets(assetIdentifiers: [video.assetIdentifier], cleanedStorageMB: 0, itemCount: 1)
                compressionResult = nil
            } catch {
                originalMoveErrorMessage = error.localizedDescription
            }
        }
    }

    private func resolveReadableLocation() async {
        guard video.hasLocation else {
            readableLocationText = "Not available"
            rawCoordinatesText = nil
            return
        }
        readableLocationText = "Loading…"
        rawCoordinatesText = nil
        if let readableLocation = await MediaLocationService.resolveLocation(latitude: video.locationLatitude, longitude: video.locationLongitude) {
            readableLocationText = readableLocation.displayName
            rawCoordinatesText = readableLocation.rawCoordinatesText
        } else {
            readableLocationText = "Unknown location"
            rawCoordinatesText = video.rawCoordinatesText
        }
    }

    private func openPhotosApp() {
        guard let url = URL(string: "photos-redirect://") else { return }
        UIApplication.shared.open(url)
    }

    private func loadPlayer() {
        guard requestID == nil else { return }
        let fetchResult = PHAsset.fetchAssets(withLocalIdentifiers: [video.assetIdentifier], options: nil)
        guard let asset = fetchResult.firstObject else {
            didFail = true
            onUnavailable(video.assetIdentifier)
            return
        }
        guard MediaReviewValidationService.validateVideoAsset(asset).isValid else {
            didFail = true
            onUnavailable(video.assetIdentifier)
            return
        }
        let options = PHVideoRequestOptions()
        options.deliveryMode = .automatic
        options.isNetworkAccessAllowed = false
        requestID = PHImageManager.default().requestPlayerItem(forVideo: asset, options: options) { item, _ in
            Task { @MainActor in
                if let item {
                    let avPlayer = AVPlayer(playerItem: item)
                    avPlayer.isMuted = true
                    player = avPlayer
                    didFail = false
                    requestID = nil
                } else {
                    didFail = true
                    requestID = nil
                    onUnavailable(video.assetIdentifier)
                }
            }
        }
    }

    private func cancelRequest() {
        if let requestID {
            PHImageManager.default().cancelImageRequest(requestID)
            self.requestID = nil
        }
    }
}

private struct SingleVideoCompressionConfirmSheet: View {
    let video: VideoCleanupItem
    let compressionLevel: VideoCompressionLevel
    let compressedSizeMB: Int
    let compressedResolution: String
    let savingsMB: Int
    let isCompressing: Bool
    let progress: VideoCompressionProgress?
    let estimatedTimeText: String
    let timeRemainingText: String
    let onCancel: () -> Void
    let onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SafetySheetContainer {
            VStack(alignment: .leading, spacing: 18) {
                SafetySheetHeader(
                    icon: "arrow.down.forward.video.fill",
                    title: "Compress This Video?",
                    subtitle: "Only this selected video will be compressed. Batch selections stay unchanged."
                )

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 118), spacing: 10)], spacing: 10) {
                    SafetyMetricView(title: "Original", value: video.originalSizeMB.storageFormatted)
                    SafetyMetricView(title: "Compressed", value: compressedSizeMB.storageFormatted)
                    SafetyMetricView(title: "Savings", value: savingsMB.storageFormatted)
                    SafetyMetricView(title: "Target", value: compressedResolution)
                    SafetyMetricView(title: "Est. Time", value: estimatedTimeText)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text(video.displayTitle)
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                    Text("Original: \(video.resolutionLabel) • \(video.frameRateLabel) • \(video.originalSizeMB.storageFormatted)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppPalette.mutedText)
                    Text("Compressed: \(compressedResolution) • \(video.frameRateLabel) • approx \(compressedSizeMB.storageFormatted)")
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppPalette.acid)
                    Text("Compression level: \(compressionLevel.rawValue)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppPalette.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .premiumGlassControl(cornerRadius: 22)

                SafetyMessageCard(
                    title: "Estimated compression time",
                    message: "Estimated time: \(estimatedTimeText). Please keep the app open until compression finishes."
                )

                SafetyMessageCard(
                    title: "Quality warning",
                    message: "Compression creates a smaller copy of this video. If you later delete the original, the original quality cannot be restored unless the original remains in Photos, Recently Deleted, iCloud, or another backup."
                )

                if isCompressing {
                    CompressionProgressPanel(
                        title: "Compressing This Video",
                        video: video,
                        progress: progress ?? VideoCompressionProgress(stage: .preparingVideo, fraction: 0.0, isEstimated: false),
                        originalSizeMB: video.originalSizeMB,
                        estimatedCompressedSizeMB: compressedSizeMB,
                        estimatedSavingsMB: savingsMB,
                        timeRemainingText: timeRemainingText
                    )
                    SafetyMessageCard(
                        title: "Keep this screen open",
                        message: "Compression is running. Memory Cleaner AI will keep the screen awake until this finishes. Your original video will not be changed."
                    )
                }

                Button {
                    onConfirm()
                } label: {
                    Label(isCompressing ? progressButtonTitle : "Compress This Video", systemImage: isCompressing ? "hourglass" : "arrow.down.forward.video.fill")
                        .font(.headline.weight(.black))
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .foregroundStyle(AppPalette.ink)
                        .background(AppPalette.actionGradient, in: .rect(cornerRadius: 28, style: .continuous))
                        .overlay { RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(AppPalette.primaryText.opacity(0.20), lineWidth: 1) }
                }
                .buttonStyle(PremiumPressButtonStyle())
                .disabled(isCompressing)
                .opacity(isCompressing ? 0.68 : 1)

                Button("Cancel") {
                    onCancel()
                    dismiss()
                }
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .premiumGlassControl(cornerRadius: 25)
                .disabled(isCompressing)
            }
        }
    }

    private var progressButtonTitle: String {
        progress?.stage.title ?? "Preparing video..."
    }
}

private struct SingleVideoCompressionSuccessSheet: View {
    let result: SavedCompressedVideoResult
    let onOpenPhotos: () -> Void
    let onMoveOriginal: () -> Void
    let onDone: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SafetySheetContainer {
            VStack(alignment: .leading, spacing: 18) {
                SafetySheetHeader(
                    icon: "checkmark.seal.fill",
                    title: "Compression Complete",
                    subtitle: "Your compressed video was saved to your Photos library."
                )

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 118), spacing: 10)], spacing: 10) {
                    SafetyMetricView(title: "Original", value: result.originalVideo.originalSizeMB.storageFormatted)
                    SafetyMetricView(title: "Compressed", value: result.compressedSizeMB.storageFormatted)
                    SafetyMetricView(title: "Saved", value: result.storageSavedMB.storageFormatted)
                    SafetyMetricView(title: "Quality", value: result.compressedResolution)
                }

                SafetyMessageCard(
                    title: "Saved to Photos",
                    message: "Compressed video saved to Photos. The original high-quality video is still kept unless you explicitly move it to Apple Photos > Recently Deleted."
                )

                SafetyMessageCard(
                    title: "Original quality warning",
                    message: "If you move the original to Recently Deleted and later empty Recently Deleted, true original quality cannot be restored from the compressed copy."
                )

                Button {
                    onOpenPhotos()
                } label: {
                    Label("Open Photos", systemImage: "photo.fill")
                        .font(.headline.weight(.black))
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .foregroundStyle(AppPalette.ink)
                        .background(AppPalette.actionGradient, in: .rect(cornerRadius: 27, style: .continuous))
                }
                .buttonStyle(PremiumPressButtonStyle())

                Button {
                    dismiss()
                    onMoveOriginal()
                } label: {
                    Label("Move Original to Recently Deleted", systemImage: "trash.fill")
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(AppPalette.danger.opacity(0.82), in: .rect(cornerRadius: 26, style: .continuous))
                }
                .buttonStyle(PremiumPressButtonStyle())

                Button("Done") {
                    onDone()
                    dismiss()
                }
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .premiumGlassControl(cornerRadius: 25)
            }
        }
    }
}

nonisolated private enum MediaCleanupCompletionKind: String, Hashable, Sendable {
    case photoDeletion
    case videoDeletion
    case videoCompression
}

private struct BatchVideoCompressionProgressState: Hashable {
    let video: VideoCleanupItem
    let index: Int
    let total: Int
    let level: VideoCompressionLevel
    let progress: VideoCompressionProgress
    let startedAt: Date
    let totalEstimatedSeconds: TimeInterval

    var overallFraction: Double {
        guard total > 0 else { return 0 }
        let completed = Double(max(0, index - 1)) / Double(total)
        let current = progress.clampedFraction / Double(total)
        return min(1.0, max(0.0, completed + current))
    }

    var overallPercentText: String {
        overallFraction.formatted(.percent.precision(.fractionLength(0)))
    }

    var estimatedCompressedSizeMB: Int {
        VideoCompressionService.estimatedCompressedSizeMB(for: video, level: level)
    }

    var estimatedSavingsMB: Int {
        max(0, video.originalSizeMB - estimatedCompressedSizeMB)
    }

    var estimatedTimeRemainingText: String {
        VideoCompressionTimeEstimator.remainingText(startedAt: startedAt, progressFraction: overallFraction, fallbackTotalSeconds: totalEstimatedSeconds)
    }
}

private enum VideoCompressionTimeEstimator {
    static func estimatedSeconds(for videos: [VideoCleanupItem], level: VideoCompressionLevel) -> TimeInterval {
        videos.reduce(0) { partialResult, video in
            partialResult + estimatedSeconds(for: video, level: level)
        }
    }

    static func estimatedSeconds(for video: VideoCleanupItem, level: VideoCompressionLevel) -> TimeInterval {
        let durationComponent = max(20.0, video.durationSeconds) * 0.16
        let sizeComponent = Double(max(20, video.originalSizeMB)) * 0.055
        let resolutionMultiplier: Double
        if video.resolutionLabel.localizedCaseInsensitiveContains("4K") {
            resolutionMultiplier = 1.70
        } else if video.resolutionLabel.localizedCaseInsensitiveContains("1080") {
            resolutionMultiplier = 1.15
        } else {
            resolutionMultiplier = 0.92
        }
        let levelMultiplier: Double
        switch level {
        case .low:
            levelMultiplier = 0.86
        case .balanced:
            levelMultiplier = 1.0
        case .high:
            levelMultiplier = 1.18
        }
        return max(35, (durationComponent + sizeComponent) * resolutionMultiplier * levelMultiplier)
    }

    static func estimateRangeText(for videos: [VideoCleanupItem], level: VideoCompressionLevel) -> String {
        estimateRangeText(seconds: estimatedSeconds(for: videos, level: level), itemCount: videos.count)
    }

    static func estimateRangeText(for video: VideoCleanupItem, level: VideoCompressionLevel) -> String {
        estimateRangeText(seconds: estimatedSeconds(for: video, level: level), itemCount: 1)
    }

    static func remainingText(startedAt: Date?, progressFraction: Double, fallbackTotalSeconds: TimeInterval) -> String {
        guard let startedAt else { return "Estimating time remaining…" }
        let progress = min(0.995, max(0, progressFraction))
        guard progress >= 0.04 else { return "Estimating time remaining…" }
        let elapsed = max(0.1, Date().timeIntervalSince(startedAt))
        guard elapsed >= 2.0 else { return "Estimating time remaining…" }
        let liveRemaining = elapsed * (1.0 - progress) / max(0.01, progress)
        let fallbackRemaining = fallbackTotalSeconds * (1.0 - progress)
        let blendedRemaining = progress < 0.18 ? max(liveRemaining, fallbackRemaining * 0.65) : liveRemaining
        return "\(durationText(seconds: blendedRemaining, approximate: true)) remaining"
    }

    private static func estimateRangeText(seconds: TimeInterval, itemCount: Int) -> String {
        let lower = max(30, seconds * 0.75)
        let upper = max(lower + 20, seconds * 1.28)
        let lowerMinutes = max(1, Int((lower / 60).rounded()))
        let upperMinutes = max(lowerMinutes, Int((upper / 60).rounded()))
        if upper < 75 { return "About 1 minute" }
        if lowerMinutes == upperMinutes { return "About \(lowerMinutes) minute\(lowerMinutes == 1 ? "" : "s")" }
        if itemCount > 1 { return "About \(lowerMinutes)–\(upperMinutes) minutes for \(itemCount) videos" }
        return "About \(lowerMinutes)–\(upperMinutes) minutes"
    }

    private static func durationText(seconds: TimeInterval, approximate: Bool) -> String {
        let totalSeconds = max(0, Int(seconds.rounded()))
        if totalSeconds < 45 { return "Less than 1 minute" }
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let remainingSeconds = totalSeconds % 60
        let prefix = approximate ? "About " : ""
        if hours > 0 {
            if minutes == 0 { return "\(prefix)\(hours) hr" }
            return "\(prefix)\(hours) hr \(minutes) min"
        }
        if minutes <= 1 && remainingSeconds > 0 {
            return "\(prefix)1 minute \(remainingSeconds) seconds"
        }
        return "\(prefix)\(max(1, minutes)) minutes"
    }
}

@MainActor
private enum CompressionWakeLock {
    private static var activeReasons: Set<String> = []

    static func acquire(_ reason: String) {
        activeReasons.insert(reason)
        UIApplication.shared.isIdleTimerDisabled = true
    }

    static func release(_ reason: String) {
        activeReasons.remove(reason)
        UIApplication.shared.isIdleTimerDisabled = !activeReasons.isEmpty
    }
}

nonisolated private struct MediaDeletionRequest: Identifiable, Hashable, Sendable {
    let id: UUID = UUID()
    let itemCount: Int
    let storageMB: Int
    let mediaLabel: String
    let completionKind: MediaCleanupCompletionKind
    let targets: [MediaDeletionTarget]
    let sourcePhotoTileIDs: Set<String>
    let sourceVideoIDs: Set<String>
    let compressedRecordIDsToRemove: Set<String>
    let shouldCompleteReviewAfterSuccess: Bool

    init(
        itemCount: Int,
        storageMB: Int,
        mediaLabel: String,
        completionKind: MediaCleanupCompletionKind,
        targets: [MediaDeletionTarget],
        sourcePhotoTileIDs: Set<String> = [],
        sourceVideoIDs: Set<String> = [],
        compressedRecordIDsToRemove: Set<String> = [],
        shouldCompleteReviewAfterSuccess: Bool = true
    ) {
        self.itemCount = itemCount
        self.storageMB = storageMB
        self.mediaLabel = mediaLabel
        self.completionKind = completionKind
        self.targets = targets
        self.sourcePhotoTileIDs = sourcePhotoTileIDs
        self.sourceVideoIDs = sourceVideoIDs
        self.compressedRecordIDsToRemove = compressedRecordIDsToRemove
        self.shouldCompleteReviewAfterSuccess = shouldCompleteReviewAfterSuccess
    }

    func retryRequest(keepingOnly failedAssetIDs: Set<String>) -> MediaDeletionRequest {
        let failedTargets = targets.filter { failedAssetIDs.contains($0.localIdentifier) }
        let ratio = targets.isEmpty ? 0 : Double(failedTargets.count) / Double(targets.count)
        return MediaDeletionRequest(
            itemCount: failedTargets.count,
            storageMB: max(0, Int((Double(storageMB) * ratio).rounded())),
            mediaLabel: mediaLabel,
            completionKind: completionKind,
            targets: failedTargets,
            sourcePhotoTileIDs: sourcePhotoTileIDs,
            sourceVideoIDs: sourceVideoIDs,
            compressedRecordIDsToRemove: compressedRecordIDsToRemove,
            shouldCompleteReviewAfterSuccess: shouldCompleteReviewAfterSuccess
        )
    }
}

nonisolated private struct MediaDeletionErrorNotice: Hashable, Sendable {
    let title: String
    let message: String
    let canUpdatePhotoAccess: Bool
}

nonisolated private struct MediaCleanupCompletionNotice: Identifiable, Hashable, Sendable {
    let id: UUID = UUID()
    let title: String
    let itemCount: Int
    let storageMB: Int
    let message: String
    let kind: MediaCleanupCompletionKind
    let shouldCompleteReview: Bool
}

private struct MediaDeletionConfirmationSheet: View {
    let request: MediaDeletionRequest
    let isDeleting: Bool
    let onCancel: () -> Void
    let onConfirm: () -> Void
    let onOpenPhotos: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SafetySheetContainer {
            VStack(alignment: .leading, spacing: 18) {
                SafetySheetHeader(icon: "trash.fill", title: "Move to Recently Deleted?", subtitle: "Review exactly what happens before anything is removed from your library.")

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 118), spacing: 10)], spacing: 10) {
                    SafetyMetricView(title: "Selected", value: "\(request.itemCount.compactCountFormatted)")
                    SafetyMetricView(title: "Estimated", value: request.storageMB.storageFormatted)
                    SafetyMetricView(title: "Destination", value: "Recently Deleted")
                }

                SafetyMessageCard(title: "Where deleted items go", message: "You’re about to delete \(request.itemCount.compactCountFormatted) \(request.mediaLabel). These photos and videos will move to Apple Photos > Recently Deleted, where they can usually be recovered for up to 30 days. To free storage immediately, you may need to permanently delete them from Recently Deleted.")
                SafetyMessageCard(title: "iCloud Photos note", message: "If iCloud Photos is enabled, deleting photos or videos from this device may also delete them from your other devices using the same iCloud Photos library. Emptying Recently Deleted is permanent.")

                if isDeleting {
                    HStack(spacing: 10) {
                        ProgressView()
                            .tint(AppPalette.acid)
                        Text("Moving items to Recently Deleted…")
                            .font(.caption.weight(.black))
                            .foregroundStyle(AppPalette.primaryText)
                    }
                    .padding(13)
                    .premiumGlassControl(cornerRadius: 18)
                }

                Button {
                    onConfirm()
                    dismiss()
                } label: {
                    Label(isDeleting ? "Moving items…" : "Move to Recently Deleted", systemImage: isDeleting ? "hourglass" : "trash.fill")
                        .font(.headline.weight(.black))
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .foregroundStyle(AppPalette.primaryText)
                        .background(
                            LinearGradient(colors: [AppPalette.danger, Color(red: 0.72, green: 0.05, blue: 0.03)], startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: .rect(cornerRadius: 28, style: .continuous)
                        )
                        .overlay { RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(AppPalette.primaryText.opacity(0.16), lineWidth: 1) }
                }
                .buttonStyle(PremiumPressButtonStyle())
                .disabled(isDeleting)
                .opacity(isDeleting ? 0.66 : 1)

                HStack(spacing: 10) {
                    Button("Cancel") {
                        onCancel()
                        dismiss()
                    }
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .premiumGlassControl(cornerRadius: 25)
                    .disabled(isDeleting)

                    Button("Open Photos") { onOpenPhotos() }
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.acid)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .premiumGlassControl(cornerRadius: 25)
                        .disabled(isDeleting)
                }
            }
        }
    }
}

private struct PendingContactDelete: Identifiable {
    let contact: ContactCleanupItem
    var id: String { contact.id }
}

private struct ContactOperationNotice {
    let title: String
    let message: String
}

private struct ContactOperationError {
    let title: String
    let message: String
    let canOpenSettings: Bool

    static func contactsPermission() -> ContactOperationError {
        ContactOperationError(
            title: "Contacts Access Needed",
            message: "Memory Cleaner AI needs Contacts access to merge or delete duplicate contacts.",
            canOpenSettings: true
        )
    }

    static func from(_ error: Error, fallbackTitle: String = "Could Not Merge Contacts", fallbackMessage: String = "Your contacts were not changed. Please check Contacts permission and try again.") -> ContactOperationError {
        if let mutationError = error as? ContactMutationError {
            let messageParts = [mutationError.errorDescription, mutationError.recoverySuggestion]
                .compactMap { $0 }
                .filter { !$0.isEmpty }
            let isPermissionDenied: Bool
            if case .permissionDenied = mutationError {
                isPermissionDenied = true
            } else {
                isPermissionDenied = false
            }
            return ContactOperationError(
                title: isPermissionDenied ? "Contacts Access Needed" : fallbackTitle,
                message: messageParts.isEmpty ? fallbackMessage : messageParts.joined(separator: " "),
                canOpenSettings: isPermissionDenied
            )
        }

        let localized = error.localizedDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        return ContactOperationError(
            title: fallbackTitle,
            message: localized.isEmpty ? fallbackMessage : "\(fallbackMessage) \(localized)",
            canOpenSettings: false
        )
    }
}

private struct ContactOperationProgressOverlay: View {
    var body: some View {
        ZStack {
            AppPalette.void.opacity(0.56)
                .ignoresSafeArea()
            VStack(spacing: 14) {
                ProgressView()
                    .tint(AppPalette.acid)
                    .scaleEffect(1.22)
                Text("Updating Contacts…")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Text("Memory Cleaner AI is updating the real Contacts app. Please keep this screen open.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
            }
            .padding(22)
            .frame(maxWidth: 300)
            .background(AppPalette.elevatedBase.opacity(0.94), in: .rect(cornerRadius: 28, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(AppPalette.acid.opacity(0.32), lineWidth: 1) }
            .shadow(color: AppPalette.acid.opacity(0.20), radius: 24, y: 12)
        }
    }
}

private struct MediaDeletionProgressOverlay: View {
    var body: some View {
        ZStack {
            AppPalette.void.opacity(0.56)
                .ignoresSafeArea()
            VStack(spacing: 14) {
                ProgressView()
                    .tint(AppPalette.acid)
                    .scaleEffect(1.22)
                Text("Moving items to Recently Deleted…")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Text("Memory Cleaner AI is deleting the real Photos library assets. Please keep the app open.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
            }
            .padding(22)
            .frame(maxWidth: 300)
            .background(AppPalette.elevatedBase.opacity(0.94), in: .rect(cornerRadius: 28, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(AppPalette.acid.opacity(0.32), lineWidth: 1) }
            .shadow(color: AppPalette.acid.opacity(0.20), radius: 24, y: 12)
        }
    }
}

private struct MediaCleanupCompletionSheet: View {
    let notice: MediaCleanupCompletionNotice
    let onOpenPhotos: () -> Void
    let onDone: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SafetySheetContainer {
            VStack(alignment: .leading, spacing: 18) {
                SafetySheetHeader(icon: notice.kind == .videoCompression ? "arrow.down.forward.video.fill" : "checkmark.seal.fill", title: notice.title, subtitle: completionSubtitle)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 118), spacing: 10)], spacing: 10) {
                    SafetyMetricView(title: "Items", value: "\(notice.itemCount.compactCountFormatted)")
                    SafetyMetricView(title: notice.kind == .videoCompression ? "Saved" : "Estimated", value: notice.storageMB.storageFormatted)
                }

                SafetyMessageCard(title: "What happened", message: notice.message)
                SafetyMessageCard(title: "Storage update note", message: "Storage savings may not fully appear until Apple Photos updates or Recently Deleted is emptied.")

                HStack(spacing: 10) {
                    Button("Open Photos") { onOpenPhotos() }
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(AppPalette.actionGradient, in: .rect(cornerRadius: 27, style: .continuous))

                    Button("Done") {
                        onDone()
                        dismiss()
                    }
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .premiumGlassControl(cornerRadius: 27)
                }
            }
        }
    }

    private var completionSubtitle: String {
        switch notice.kind {
        case .videoCompression:
            return "Compressed videos are now available in the Compressed by App review section."
        default:
            return "You can recover deleted items from Apple Photos > Recently Deleted for a limited time."
        }
    }
}

private struct VideoCompressionPreviewSheet: View {
    let videos: [VideoCleanupItem]
    let compressionLevel: VideoCompressionLevel
    let compressedSizeProvider: (VideoCleanupItem) -> Int
    let isCompressing: Bool
    let progressState: BatchVideoCompressionProgressState?
    let onKeepBoth: () -> Void
    let onReplaceOriginal: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SafetySheetContainer {
            VStack(alignment: .leading, spacing: 18) {
                SafetySheetHeader(icon: "video.badge.checkmark", title: "Review Compression", subtitle: "Compression creates smaller copies. Originals are never removed unless you explicitly choose that after the copy is ready.")

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 118), spacing: 10)], spacing: 10) {
                    SafetyMetricView(title: "Videos", value: "\(videos.count.compactCountFormatted)")
                    SafetyMetricView(title: "Original", value: originalSizeMB.storageFormatted)
                    SafetyMetricView(title: "Compressed", value: compressedSizeMB.storageFormatted)
                    SafetyMetricView(title: "Savings", value: savingsMB.storageFormatted)
                    SafetyMetricView(title: "Est. Time", value: estimatedTimeText)
                }

                SafetyMessageCard(
                    title: "Estimated compression time",
                    message: "Estimated time: \(estimatedTimeText). Please keep the app open until compression finishes."
                )

                LazyVStack(spacing: 10) {
                    ForEach(videos.prefix(6)) { video in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(video.displayTitle)
                                .font(.headline.weight(.black))
                                .foregroundStyle(AppPalette.primaryText)
                            Text("Original: \(video.resolutionLabel) • \(video.frameRateLabel) • \(video.originalSizeMB.storageFormatted)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppPalette.mutedText)
                            Text("Compressed: \(compressedResolution(for: video)) • \(video.frameRateLabel) • \(compressedSizeProvider(video).storageFormatted)")
                                .font(.caption.weight(.black))
                                .foregroundStyle(AppPalette.acid)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(13)
                        .premiumGlassControl(cornerRadius: 20)
                    }
                }

                SafetyMessageCard(title: "Quality warning", message: "If you delete the original high-quality video, the compressed version cannot be restored back to true original quality unless the original remains in Photos, Recently Deleted, iCloud, or another backup.")

                if let progressState, isCompressing {
                    BatchCompressionProgressPanel(state: progressState)
                    SafetyMessageCard(
                        title: "Keep this screen open",
                        message: "Compression is running. Memory Cleaner AI will keep the screen awake until this finishes. Originals are never deleted until compressed copies are saved and you explicitly choose what happens next."
                    )
                }

                Button {
                    onKeepBoth()
                } label: {
                    Label(isCompressing ? (progressState?.progress.stage.title ?? "Preparing video...") : "Keep Original and Compressed Copy", systemImage: isCompressing ? "hourglass" : "checkmark.shield.fill")
                        .font(.headline.weight(.black))
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .foregroundStyle(AppPalette.ink)
                        .background(AppPalette.actionGradient, in: .rect(cornerRadius: 28, style: .continuous))
                }
                .buttonStyle(PremiumPressButtonStyle())
                .disabled(isCompressing)
                .opacity(isCompressing ? 0.68 : 1)

                Button {
                    onReplaceOriginal()
                } label: {
                    Label(isCompressing ? (progressState?.progress.stage.title ?? "Preparing video...") : "Replace Original With Compressed Copy", systemImage: isCompressing ? "hourglass" : "arrow.triangle.2.circlepath")
                        .font(.headline.weight(.black))
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .foregroundStyle(AppPalette.primaryText)
                        .background(AppPalette.danger.opacity(0.82), in: .rect(cornerRadius: 27, style: .continuous))
                }
                .buttonStyle(PremiumPressButtonStyle())
                .disabled(isCompressing)
                .opacity(isCompressing ? 0.68 : 1)

                Button("Keep Original Only") { dismiss() }
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .premiumGlassControl(cornerRadius: 25)
                    .disabled(isCompressing)
            }
        }
        .interactiveDismissDisabled(isCompressing)
    }

    private var originalSizeMB: Int { videos.reduce(0) { $0 + $1.originalSizeMB } }
    private var compressedSizeMB: Int { videos.reduce(0) { $0 + compressedSizeProvider($1) } }
    private var savingsMB: Int { max(0, originalSizeMB - compressedSizeMB) }
    private var estimatedTimeText: String { VideoCompressionTimeEstimator.estimateRangeText(for: videos, level: compressionLevel) }

    private func compressedResolution(for video: VideoCleanupItem) -> String {
        VideoCompressionService.compressedResolution(for: video, level: compressionLevel)
    }
}

private struct CompressionProgressPanel: View {
    let title: String
    let video: VideoCleanupItem
    let progress: VideoCompressionProgress
    let originalSizeMB: Int
    let estimatedCompressedSizeMB: Int
    let estimatedSavingsMB: Int
    let timeRemainingText: String

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "arrow.down.forward.video.fill")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.ink)
                    .frame(width: 44, height: 44)
                    .background(AppPalette.actionGradient, in: .circle)
                    .shadow(color: AppPalette.acid.opacity(0.28), radius: 12, y: 7)

                VStack(alignment: .leading, spacing: 5) {
                    Text(title)
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                    Text(video.displayTitle)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Text(progress.percentText)
                    .font(.system(.title3, weight: .black).width(.condensed))
                    .foregroundStyle(AppPalette.acid)
                    .contentTransition(.numericText())
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(progress.stage.title)
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                    Spacer()
                    Text(progress.isEstimated ? "Estimated" : "Live")
                        .font(.caption2.weight(.black))
                        .foregroundStyle(AppPalette.ink)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(AppPalette.actionGradient, in: .capsule)
                }

                PremiumProgressBar(fraction: progress.clampedFraction)

                Text(progress.stage.detail)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineSpacing(2)

                Text("Estimated time remaining: \(timeRemainingText)")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                    .contentTransition(.numericText())
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 118), spacing: 10)], spacing: 10) {
                SafetyMetricView(title: "Original", value: originalSizeMB.storageFormatted)
                SafetyMetricView(title: "Estimated", value: estimatedCompressedSizeMB.storageFormatted)
                SafetyMetricView(title: "Savings", value: estimatedSavingsMB.storageFormatted)
            }
        }
        .padding(16)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(AppPalette.acid.opacity(0.18))
                .frame(width: 150, height: 150)
                .blur(radius: 30)
                .offset(x: 62, y: -64)
        }
        .memoryCard(cornerRadius: 28)
        .animation(.smooth(duration: 0.22), value: progress.clampedFraction)
    }
}

private struct BatchCompressionProgressPanel: View {
    let state: BatchVideoCompressionProgressState

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "video.badge.checkmark")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.ink)
                    .frame(width: 44, height: 44)
                    .background(AppPalette.actionGradient, in: .circle)
                    .shadow(color: AppPalette.acid.opacity(0.28), radius: 12, y: 7)

                VStack(alignment: .leading, spacing: 5) {
                    Text("Compressing Videos")
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                    Text("Video \(state.index) of \(state.total)")
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppPalette.acid)
                }

                Spacer(minLength: 8)

                Text(state.overallPercentText)
                    .font(.system(.title3, weight: .black).width(.condensed))
                    .foregroundStyle(AppPalette.acid)
                    .contentTransition(.numericText())
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Current video: \(state.progress.percentText)")
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                    Spacer()
                    Text(state.progress.stage.title)
                        .font(.caption2.weight(.black))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineLimit(1)
                }
                PremiumProgressBar(fraction: state.progress.clampedFraction)
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Overall progress")
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                    Spacer()
                    Text(state.overallPercentText)
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppPalette.acid)
                }
                PremiumProgressBar(fraction: state.overallFraction)
            }

            Text("Estimated time remaining: \(state.estimatedTimeRemainingText)")
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .contentTransition(.numericText())

            VStack(alignment: .leading, spacing: 7) {
                Text("Current")
                    .font(.caption2.weight(.black))
                    .foregroundStyle(AppPalette.secondaryText)
                Text(state.video.displayTitle)
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                    .lineLimit(1)
                Text("Original: \(state.video.originalSizeMB.storageFormatted) • Estimated compressed: \(state.estimatedCompressedSizeMB.storageFormatted) • Saves \(state.estimatedSavingsMB.storageFormatted)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(13)
            .premiumGlassControl(cornerRadius: 20)

            if state.progress.isEstimated {
                Text("Compression is still running. Save/verify progress is estimated while Photos finishes writing the compressed copy.")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppPalette.secondaryText)
                    .lineSpacing(2)
            }
        }
        .padding(16)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(AppPalette.acid.opacity(0.18))
                .frame(width: 150, height: 150)
                .blur(radius: 30)
                .offset(x: 62, y: -64)
        }
        .memoryCard(cornerRadius: 28)
        .animation(.smooth(duration: 0.22), value: state.progress.clampedFraction)
        .animation(.smooth(duration: 0.22), value: state.overallFraction)
    }
}

private struct PremiumProgressBar: View {
    let fraction: Double

    var body: some View {
        GeometryReader { proxy in
            let width = max(0, proxy.size.width * min(1.0, max(0.0, fraction)))
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(AppPalette.background.opacity(0.82))
                    .overlay { Capsule().stroke(AppPalette.border.opacity(0.58), lineWidth: 1) }
                Capsule()
                    .fill(AppPalette.actionGradient)
                    .frame(width: width)
                    .shadow(color: AppPalette.acid.opacity(0.36), radius: 10, y: 4)
            }
        }
        .frame(height: 12)
        .accessibilityLabel("Compression progress")
        .accessibilityValue(fraction.formatted(.percent.precision(.fractionLength(0))))
    }
}

private struct RecentlyDeletedGuideSheet: View {
    let onOpenPhotos: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SafetySheetContainer {
            VStack(alignment: .leading, spacing: 18) {
                SafetySheetHeader(icon: "photo.stack.fill", title: "Recently Deleted", subtitle: "Deleted photos and videos move to Apple Photos > Recently Deleted when supported.")
                SafetyMessageCard(title: "How to find it", message: "Open Photos, tap Albums, scroll to Utilities, tap Recently Deleted, unlock with Face ID or your passcode if required, then recover items or permanently delete them there.")
                SafetyMessageCard(title: "Important", message: "Items can usually be recovered for up to 30 days. Permanently deleting them from Recently Deleted cannot be undone and is what typically frees storage immediately.")
                Button {
                    onOpenPhotos()
                } label: {
                    Label("Open Photos", systemImage: "photo.fill")
                        .font(.headline.weight(.black))
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .foregroundStyle(AppPalette.ink)
                        .background(AppPalette.actionGradient, in: .rect(cornerRadius: 28, style: .continuous))
                }
                .buttonStyle(PremiumPressButtonStyle())

                Button("Done") { dismiss() }
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .premiumGlassControl(cornerRadius: 25)
            }
        }
    }
}

private struct CompressedVideoRecordRow: View {
    let record: CompressedVideoRecord
    let onOpenPhotos: () -> Void
    let onDeleteCompressedCopy: () -> Void
    @State private var isExpanded: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "play.rectangle.fill")
                    .font(.title3.weight(.black))
                    .foregroundStyle(AppPalette.ink)
                    .frame(width: 52, height: 58)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 18, style: .continuous))
                    .shadow(color: AppPalette.acid.opacity(0.22), radius: 12, y: 7)

                VStack(alignment: .leading, spacing: 5) {
                    Text(record.displayTitle)
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                        .lineLimit(2)
                    Text(record.statusText)
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppPalette.acid)
                    Text("Saved \(record.storageSavedMB.storageFormatted) • \(record.originalResolution) → \(record.compressedResolution)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppPalette.mutedText)
                }
                Spacer(minLength: 4)
                Button {
                    withAnimation(.snappy(duration: 0.2)) { isExpanded.toggle() }
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppPalette.acid)
                        .frame(width: 36, height: 36)
                        .background(AppPalette.background.opacity(0.62), in: .circle)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
                .buttonStyle(PremiumPressButtonStyle())
            }

            if isExpanded {
                VStack(alignment: .leading, spacing: 8) {
                    detailLine("Original", "\(record.originalResolution) • \(record.originalFrameRate) • \(record.originalSizeMB.storageFormatted)")
                    detailLine("Compressed", "\(record.compressedResolution) • \(record.compressedFrameRate) • \(record.compressedSizeMB.storageFormatted)")
                    detailLine("Original date", record.originalRecordedDateText)
                    detailLine("Compressed date", record.compressedDate.formatted(date: .abbreviated, time: .shortened))
                    detailLine("Original status", record.statusText)
                }
                .padding(12)
                .premiumGlassControl(cornerRadius: 18)
                .transition(.opacity.combined(with: .move(edge: .top)))

                HStack(spacing: 10) {
                    Button("Open Photos") { onOpenPhotos() }
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppPalette.acid)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .premiumGlassControl(cornerRadius: 22)

                    Button("Remove From List") { onDeleteCompressedCopy() }
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(AppPalette.danger.opacity(0.78), in: .rect(cornerRadius: 22, style: .continuous))
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(15)
        .background(AppPalette.elevatedBase.opacity(0.54), in: .rect(cornerRadius: 26, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(AppPalette.border.opacity(0.56), lineWidth: 1) }
    }

    private func detailLine(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(label)
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.secondaryText)
            Spacer(minLength: 12)
            Text(value)
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.primaryText)
                .multilineTextAlignment(.trailing)
        }
    }
}

private struct SafetySheetContainer<Content: View>: View {
    let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [AppPalette.secondaryBackground, AppPalette.background, .black], startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            ScrollView {
                content()
                    .padding(.horizontal, 20)
                    .padding(.top, 20)
                    .padding(.bottom, 30)
            }
            .scrollIndicators(.hidden)
        }
        .tint(AppPalette.acid)
    }
}

private struct SafetySheetHeader: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title2.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 54, height: 54)
                .background(AppPalette.actionGradient, in: .rect(cornerRadius: 19, style: .continuous))
                .shadow(color: AppPalette.acid.opacity(0.24), radius: 14, y: 8)
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(.title2, weight: .black).width(.compressed))
                    .foregroundStyle(AppPalette.primaryText)
                Text(subtitle)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineSpacing(2)
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .memoryCard(cornerRadius: 30)
    }
}

private struct SafetyMetricView: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(value)
                .font(.system(.headline, weight: .black).width(.condensed))
                .foregroundStyle(AppPalette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            Text(title)
                .font(.caption2.weight(.black))
                .foregroundStyle(AppPalette.mutedText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .premiumGlassControl(cornerRadius: 17)
    }
}

private struct SafetyMessageCard: View {
    let title: String
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.primaryText)
            Text(message)
                .font(.caption.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(15)
        .memoryCard(cornerRadius: 24)
    }
}
