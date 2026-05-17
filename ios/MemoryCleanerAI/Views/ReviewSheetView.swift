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
        let tiles = cluster.photoGroups.isEmpty ? cluster.tiles : cluster.photoGroups.flatMap(\.tiles)
        _selectedTileIDs = State(initialValue: Set(tiles.filter { !$0.isKeeper && !$0.isFavorite }.map(\.id)))
        _isPhotoGridPreparing = State(initialValue: tiles.contains { $0.assetIdentifier != nil })
    }

    var body: some View {
        NavigationStack {
            ZStack {
                sheetBackground

                ScrollView {
                    VStack(spacing: 22) {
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
                        } else if cluster.photoGroups.isEmpty {
                            photoGrid
                        } else {
                            groupedResults
                        }

                        safetyCard
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 28)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(cluster.kind == .similar ? "Similar Photos" : cluster.title)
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
            guard displayTiles.contains(where: { $0.assetIdentifier != nil }) else {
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
                metric("Similar Groups Found", value: "\(cluster.photoGroups.count)")
                metric("Photos Reviewed", value: "\(reviewedPhotoCount.compactCountFormatted)")
                metric("Recommended for Deletion", value: "\(selectedTileIDs.count.compactCountFormatted)")
                metric("Recommended to Keep", value: "\(recommendedKeepCount.compactCountFormatted)")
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

            ForEach(Array(cluster.photoGroups.enumerated()), id: \.element.id) { index, group in
                SimilarPhotoGroupView(
                    group: group,
                    selectedTileIDs: $selectedTileIDs,
                    previewTile: $previewTile
                )
                .contentReveal(delay: min(0.16, Double(index) * 0.018))
            }
        }
    }

    private var photoGrid: some View {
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
            Text("No Similar Photos Found")
                .font(.system(.title3, weight: .black).width(.compressed))
                .foregroundStyle(AppPalette.primaryText)
            Text("Your photo library looks clean. We did not find any similar photo groups to review.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
            Button("Scan Again") {
                Task { await viewModel.startSmartScan() }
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
            HStack {
                Text("\(selectedTileIDs.count.compactCountFormatted) selected")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Spacer()
                Text("\(selectedStorageMB.storageFormatted) Can Be Freed")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                    .contentTransition(.numericText())
            }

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

    private var displayTiles: [PhotoTile] {
        cluster.photoGroups.isEmpty ? cluster.tiles : cluster.photoGroups.flatMap(\.tiles)
    }

    private var displayTileCount: Int {
        displayTiles.count
    }

    private var reviewedPhotoCount: Int {
        cluster.photoGroups.isEmpty ? cluster.itemCount : displayTiles.count
    }

    private var recommendedKeepCount: Int {
        let groupKeepCount = cluster.photoGroups.reduce(0) { $0 + $1.recommendedKeepCount }
        return groupKeepCount > 0 ? groupKeepCount : cluster.tiles.filter(\.isKeeper).count
    }

    private var selectedStorageMB: Int {
        displayTiles
            .filter { selectedTileIDs.contains($0.id) }
            .reduce(0) { partialResult, tile in partialResult + tile.estimatedSizeMB }
    }

    private var recommendedDeletionIDs: Set<String> {
        Set(displayTiles.filter { !$0.isKeeper && !$0.isFavorite }.map(\.id))
    }

    private var hasNoRealResults: Bool {
        (cluster.kind == .similar || cluster.kind == .duplicates) && cluster.photoGroups.isEmpty && cluster.reclaimableMB == 0
    }

    private var summarySubtitle: String {
        if hasNoRealResults { return cluster.subtitle }
        if cluster.photoGroups.isEmpty { return cluster.subtitle }
        return "\(cluster.photoGroups.count) groups found. Best results are protected and lower-quality matches are selected."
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

    private func toggle(_ tile: PhotoTile) {
        guard !tile.isKeeper else { return }
        withAnimation(.snappy(duration: 0.18)) {
            if selectedTileIDs.contains(tile.id) {
                selectedTileIDs.remove(tile.id)
            } else {
                selectedTileIDs.insert(tile.id)
            }
        }
    }

    private func openPhotoSettings() {
        guard let settingsURL = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(settingsURL)
    }
}

private struct SimilarPhotoGroupView: View {
    let group: CleanerPhotoGroup
    @Binding var selectedTileIDs: Set<String>
    @Binding var previewTile: PhotoTile?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(group.title)
                        .font(.system(.headline, weight: .black).width(.condensed))
                        .foregroundStyle(AppPalette.primaryText)
                    Text(group.subtitle)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppPalette.mutedText)
                }
                Spacer()
                Text(group.reclaimableMB.storageFormatted)
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(AppPalette.elevatedBase.opacity(0.72), in: .capsule)
                    .overlay { Capsule().stroke(AppPalette.brightStroke.opacity(0.58), lineWidth: 1) }
            }

            ScrollView(.horizontal) {
                LazyHStack(spacing: 12) {
                    ForEach(group.tiles) { tile in
                        Button {
                            if tile.isKeeper {
                                previewTile = tile
                            } else {
                                toggle(tile)
                            }
                        } label: {
                            PhotoReviewTileView(tile: tile, isSelected: selectedTileIDs.contains(tile.id))
                                .frame(width: 124)
                        }
                        .buttonStyle(PremiumPressButtonStyle())
                        .accessibilityLabel(tile.isKeeper ? "Best Result" : "Toggle similar photo for cleanup")
                    }
                }
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .contentMargins(.horizontal, 2)
        }
        .padding(15)
        .background(AppPalette.elevatedBase.opacity(0.54), in: .rect(cornerRadius: 26, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(AppPalette.border.opacity(0.56), lineWidth: 1)
        }
        .shadow(color: AppPalette.background.opacity(0.42), radius: 14, y: 8)
    }

    private func toggle(_ tile: PhotoTile) {
        guard !tile.isKeeper else { return }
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
                VStack(alignment: .leading, spacing: 5) {
                    Text(tile.isKeeper ? "Best Result" : "\(tile.qualityScore)")
                        .font(.caption2.weight(.black))
                        .foregroundStyle(tile.isKeeper ? AppPalette.ink : AppPalette.primaryText)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(tile.isKeeper ? AppPalette.actionGradient : LinearGradient(colors: [AppPalette.background.opacity(0.82), AppPalette.elevatedBase.opacity(0.68)], startPoint: .topLeading, endPoint: .bottomTrailing), in: .capsule)
                        .overlay { Capsule().stroke(tile.isKeeper ? AppPalette.primaryText.opacity(0.24) : AppPalette.border.opacity(0.50), lineWidth: 1) }

                    badgeStack
                }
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
                    .stroke(tile.isKeeper ? AppPalette.acid : (isSelected ? AppPalette.acid : AppPalette.border.opacity(0.62)), lineWidth: (isSelected || tile.isKeeper) ? 2 : 1)
            }
            .shadow(color: (isSelected || tile.isKeeper) ? AppPalette.acid.opacity(0.24) : AppPalette.background.opacity(0.48), radius: (isSelected || tile.isKeeper) ? 17 : 9, y: 8)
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

    @ViewBuilder
    private var badgeStack: some View {
        let badges = badges(for: tile)
        if !badges.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(badges, id: \.self) { badge in
                    Text(badge)
                        .font(.system(size: 9, weight: .black, design: .rounded))
                        .foregroundStyle(AppPalette.primaryText)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                        .background(AppPalette.background.opacity(0.76), in: .capsule)
                        .overlay { Capsule().stroke(AppPalette.border.opacity(0.48), lineWidth: 1) }
                }
            }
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

    private func badges(for tile: PhotoTile) -> [String] {
        var badges: [String] = []
        if tile.isFavorite { badges.append("Favorite") }
        if tile.isEdited { badges.append("Edited") }
        if tile.isScreenshot { badges.append("Screenshot") }
        if tile.isLowerQuality { badges.append("Lower Quality") }
        return Array(badges.prefix(2))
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
        let targetSize = CGSize(width: 124 * scale, height: 160 * scale)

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
