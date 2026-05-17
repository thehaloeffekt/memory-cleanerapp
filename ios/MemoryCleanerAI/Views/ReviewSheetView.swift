import SwiftUI
import Photos

struct ReviewSheetView: View {
    let cluster: CleanerCluster
    let viewModel: CleanerViewModel
    @State private var selectedTileIDs: Set<String>
    @State private var previewTile: PhotoTile?
    @State private var isPhotoGridPreparing: Bool = true

    init(cluster: CleanerCluster, viewModel: CleanerViewModel) {
        self.cluster = cluster
        self.viewModel = viewModel
        _selectedTileIDs = State(initialValue: Set(cluster.tiles.filter { !$0.isKeeper }.map(\.id)))
        _isPhotoGridPreparing = State(initialValue: cluster.tiles.contains { $0.assetIdentifier != nil })
    }

    var body: some View {
        NavigationStack {
            ZStack {
                sheetBackground

                ScrollView {
                    VStack(spacing: 22) {
                        summaryCard
                        photoGrid
                        safetyCard
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 28)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(cluster.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        viewModel.selectedCluster = nil
                    }
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                }
            }
            .safeAreaInset(edge: .bottom) {
                actionBar
            }
            .alert("Preview", isPresented: previewBinding) {
                Button("Close", role: .cancel) { previewTile = nil }
            } message: {
                if let previewTile {
                    Text("Quality score: \(previewTile.qualityScore). This placeholder represents a full-size preview before deletion.")
                }
            }
        }
        .tint(AppPalette.acid)
        .sensoryFeedback(.selection, trigger: selectedTileIDs.count)
        .task(id: cluster.id) {
            guard cluster.tiles.contains(where: { $0.assetIdentifier != nil }) else {
                isPhotoGridPreparing = false
                return
            }
            isPhotoGridPreparing = true
            try? await Task.sleep(for: .milliseconds(180))
            withAnimation(.smooth(duration: 0.22)) {
                isPhotoGridPreparing = false
            }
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

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Review before deleting")
                        .font(.system(.title2, weight: .black).width(.compressed))
                        .foregroundStyle(AppPalette.primaryText)
                    Text(cluster.subtitle)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                        .lineSpacing(2)
                }
                Spacer()
                Text(cluster.reclaimableMB.storageFormatted)
                    .font(.system(.headline, weight: .black).width(.condensed))
                    .foregroundStyle(AppPalette.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(AppPalette.actionGradient, in: .capsule)
                    .shadow(color: AppPalette.acid.opacity(0.24), radius: 12, y: 7)
            }

            HStack(spacing: 10) {
                metric("AI confidence", value: cluster.confidence.formatted(.percent.precision(.fractionLength(0))))
                metric("Selected", value: "\(selectedTileIDs.count)")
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

    @ViewBuilder
    private var photoGrid: some View {
        if isPhotoGridPreparing {
            PhotoGridLoadingView(tileCount: max(6, cluster.tiles.count))
                .transition(.opacity.combined(with: .scale(scale: 0.985, anchor: .top)))
        } else {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 102), spacing: 12)], spacing: 12) {
                ForEach(cluster.tiles) { tile in
                    Button {
                        if tile.isKeeper {
                            previewTile = tile
                        } else {
                            toggle(tile)
                        }
                    } label: {
                        PhotoReviewTileView(tile: tile, isSelected: selectedTileIDs.contains(tile.id))
                    }
                    .buttonStyle(PremiumPressButtonStyle())
                    .accessibilityLabel(tile.isKeeper ? "Best photo kept" : "Toggle photo for cleanup")
                }
            }
            .transition(.opacity.combined(with: .move(edge: .bottom)))
        }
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
                Text("The best shot is pinned. Tap any selected tile to keep it instead.")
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
            Button(role: .destructive) {
                withAnimation(.snappy) {
                    viewModel.completeReview(for: cluster)
                }
            } label: {
                Label("Clean \(selectedTileIDs.count) items", systemImage: "trash.fill")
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
            .disabled(selectedTileIDs.isEmpty)
            .opacity(selectedTileIDs.isEmpty ? 0.46 : 1)

            Button("Keep everything") {
                withAnimation(.snappy) {
                    selectedTileIDs.removeAll()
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

    private var previewBinding: Binding<Bool> {
        Binding(
            get: { previewTile != nil },
            set: { isPresented in
                if !isPresented { previewTile = nil }
            }
        )
    }

    private func metric(_ title: String, value: String) -> some View {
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

    private func toggle(_ tile: PhotoTile) {
        withAnimation(.snappy(duration: 0.18)) {
            if selectedTileIDs.contains(tile.id) {
                selectedTileIDs.remove(tile.id)
            } else {
                selectedTileIDs.insert(tile.id)
            }
        }
    }
}

private struct PhotoReviewTileView: View {
    let tile: PhotoTile
    let isSelected: Bool
    @State private var thumbnail: UIImage?
    @State private var requestID: PHImageRequestID?
    @State private var didFailThumbnail: Bool = false

    var body: some View {
        AppPalette.background.opacity(0.92)
            .aspectRatio(0.78, contentMode: .fit)
            .overlay {
                ZStack {
                    placeholderArtwork

                    if let thumbnail {
                        Image(uiImage: thumbnail)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .transition(.opacity.combined(with: .scale(scale: 1.02)))
                            .allowsHitTesting(false)
                    }
                }
            }
            .clipShape(.rect(cornerRadius: 24, style: .continuous))
            .loadingShimmer(isActive: tile.assetIdentifier != nil && thumbnail == nil && !didFailThumbnail)
            .overlay(alignment: .topLeading) {
                Text(tile.isKeeper ? "KEEP" : "\(tile.qualityScore)")
                    .font(.caption2.weight(.black))
                    .foregroundStyle(tile.isKeeper ? AppPalette.ink : AppPalette.primaryText)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(tile.isKeeper ? AppPalette.actionGradient : LinearGradient(colors: [AppPalette.background.opacity(0.82), AppPalette.elevatedBase.opacity(0.68)], startPoint: .topLeading, endPoint: .bottomTrailing), in: .capsule)
                    .overlay { Capsule().stroke(tile.isKeeper ? AppPalette.primaryText.opacity(0.24) : AppPalette.border.opacity(0.50), lineWidth: 1) }
                    .padding(8)
            }
            .overlay(alignment: .topTrailing) {
                if !tile.isKeeper {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3.weight(.black))
                        .foregroundStyle(isSelected ? AppPalette.acid : AppPalette.secondaryText)
                        .symbolEffect(.pulse, value: isSelected)
                        .shadow(color: isSelected ? AppPalette.acid.opacity(0.50) : AppPalette.background.opacity(0.40), radius: 8)
                        .padding(8)
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(isSelected ? AppPalette.acid : AppPalette.border.opacity(0.62), lineWidth: isSelected ? 2 : 1)
            }
            .shadow(color: isSelected ? AppPalette.acid.opacity(0.24) : AppPalette.background.opacity(0.48), radius: isSelected ? 17 : 9, y: 8)
            .scaleEffect(isSelected ? 1.015 : 1)
            .contentShape(.rect(cornerRadius: 24, style: .continuous))
            .animation(.snappy(duration: 0.18), value: isSelected)
            .animation(.snappy(duration: 0.22), value: thumbnail)
            .onAppear(perform: loadThumbnail)
            .onDisappear(perform: cancelThumbnailRequest)
            .onChange(of: tile.assetIdentifier) { _, _ in
                cancelThumbnailRequest()
                thumbnail = nil
                didFailThumbnail = false
                loadThumbnail()
            }
    }

    private var placeholderArtwork: some View {
        ZStack {
            LinearGradient(
                colors: [tile.isKeeper ? AppPalette.acid.opacity(0.58) : AppPalette.acid.opacity(0.18), AppPalette.graphite.opacity(0.90), AppPalette.background.opacity(0.86)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Image(systemName: tile.symbolName)
                .font(.system(size: 31, weight: .black))
                .foregroundStyle(tile.isKeeper ? AppPalette.ink : AppPalette.primaryText.opacity(0.92))
                .shadow(color: AppPalette.acid.opacity(0.28), radius: 9, y: 4)
                .allowsHitTesting(false)
        }
    }

    private func loadThumbnail() {
        guard thumbnail == nil, requestID == nil else { return }

        guard let assetIdentifier = tile.assetIdentifier else {
            didFailThumbnail = true
            return
        }

        let fetchResult = PHAsset.fetchAssets(withLocalIdentifiers: [assetIdentifier], options: nil)
        guard let asset = fetchResult.firstObject else {
            didFailThumbnail = true
            return
        }

        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        options.isSynchronous = false

        let scale = UIScreen.main.scale
        let targetSize = CGSize(width: 122 * scale, height: 158 * scale)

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
