import SwiftUI

struct ReviewSheetView: View {
    let cluster: CleanerCluster
    let viewModel: CleanerViewModel
    @State private var selectedTileIDs: Set<String>
    @State private var previewTile: PhotoTile?

    init(cluster: CleanerCluster, viewModel: CleanerViewModel) {
        self.cluster = cluster
        self.viewModel = viewModel
        _selectedTileIDs = State(initialValue: Set(cluster.tiles.filter { !$0.isKeeper }.map(\.id)))
    }

    var body: some View {
        NavigationStack {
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
            .navigationTitle(cluster.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        viewModel.selectedCluster = nil
                    }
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
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Review before deleting")
                        .font(.title2.weight(.black))
                    Text(cluster.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(cluster.reclaimableMB.storageFormatted)
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.deepTeal)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(AppPalette.electricMint.opacity(0.25), in: .capsule)
            }

            HStack(spacing: 10) {
                metric("AI confidence", value: cluster.confidence.formatted(.percent.precision(.fractionLength(0))))
                metric("Selected", value: "\(selectedTileIDs.count)")
            }
        }
        .padding(18)
        .background(.regularMaterial, in: .rect(cornerRadius: 26, style: .continuous))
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
                .buttonStyle(.plain)
                .accessibilityLabel(tile.isKeeper ? "Best photo kept" : "Toggle photo for cleanup")
            }
        }
    }

    private var safetyCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "hand.raised.fill")
                .foregroundStyle(AppPalette.deepTeal)
                .frame(width: 42, height: 42)
                .background(AppPalette.electricMint.opacity(0.25), in: .circle)
            VStack(alignment: .leading, spacing: 3) {
                Text("Safe cleanup")
                    .font(.headline.weight(.bold))
                Text("The best shot is pinned. Tap any selected tile to keep it instead.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(16)
        .background(.thinMaterial, in: .rect(cornerRadius: 22, style: .continuous))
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
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .disabled(selectedTileIDs.isEmpty)

            Button("Keep everything") {
                withAnimation(.snappy) {
                    selectedTileIDs.removeAll()
                }
            }
            .font(.footnote.weight(.bold))
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .background(.regularMaterial)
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
                .font(.headline.weight(.black))
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.white.opacity(0.5), in: .rect(cornerRadius: 16, style: .continuous))
    }

    private func toggle(_ tile: PhotoTile) {
        if selectedTileIDs.contains(tile.id) {
            selectedTileIDs.remove(tile.id)
        } else {
            selectedTileIDs.insert(tile.id)
        }
    }
}

private struct PhotoReviewTileView: View {
    let tile: PhotoTile
    let isSelected: Bool

    var body: some View {
        Color(.secondarySystemBackground)
            .aspectRatio(0.78, contentMode: .fit)
            .overlay {
                ZStack {
                    LinearGradient(
                        colors: [tile.isKeeper ? AppPalette.electricMint.opacity(0.65) : .white.opacity(0.20), .black.opacity(0.18)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Image(systemName: tile.symbolName)
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(.white.opacity(0.92))
                        .allowsHitTesting(false)
                }
            }
            .clipShape(.rect(cornerRadius: 22, style: .continuous))
            .overlay(alignment: .topLeading) {
                Text(tile.isKeeper ? "KEEP" : "\(tile.qualityScore)")
                    .font(.caption2.weight(.black))
                    .foregroundStyle(tile.isKeeper ? AppPalette.ink : .white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(tile.isKeeper ? AppPalette.electricMint : .black.opacity(0.35), in: .capsule)
                    .padding(8)
            }
            .overlay(alignment: .topTrailing) {
                if !tile.isKeeper {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(isSelected ? AppPalette.electricMint : .white.opacity(0.8))
                        .padding(8)
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(isSelected ? AppPalette.electricMint : .white.opacity(0.18), lineWidth: isSelected ? 2 : 1)
            }
    }
}
