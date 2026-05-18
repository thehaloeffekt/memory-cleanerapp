import SwiftUI

struct FAQView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var searchText: String = ""
    @State private var selectedCategory: String = "All"
    @State private var expandedItemID: String? = FAQItem.all.first?.id
    @State private var supportNotice: String?

    private let items: [FAQItem] = FAQItem.all

    var body: some View {
        ZStack {
            AmbientBackgroundView()

            VStack(spacing: 0) {
                header

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 16) {
                        heroCard
                        searchField
                        categoryChips

                        if groupedFilteredItems.isEmpty {
                            emptyState
                        } else {
                            ForEach(groupedFilteredItems, id: \.category) { group in
                                faqCategorySection(title: group.category, items: group.items)
                            }
                        }

                        supportCard
                    }
                    .padding(.horizontal, horizontalPadding)
                    .padding(.top, 12)
                    .padding(.bottom, 34)
                }
                .scrollIndicators(.hidden)
            }
        }
        .animation(.snappy(duration: 0.24), value: searchText)
        .animation(.snappy(duration: 0.24), value: selectedCategory)
        .animation(.snappy(duration: 0.24), value: expandedItemID)
        .alert("Support coming soon", isPresented: supportAlertBinding) {
            Button("Done", role: .cancel) { supportNotice = nil }
        } message: {
            Text(supportNotice ?? "This support option can be connected once the final support channel is added.")
        }
    }

    private var horizontalPadding: CGFloat {
        UIDevice.current.userInterfaceIdiom == .pad ? 28 : 20
    }

    private var supportAlertBinding: Binding<Bool> {
        Binding(
            get: { supportNotice != nil },
            set: { isPresented in
                if !isPresented { supportNotice = nil }
            }
        )
    }

    private var categories: [String] {
        var orderedCategories: [String] = ["All"]
        for item in items where !orderedCategories.contains(item.category) {
            orderedCategories.append(item.category)
        }
        return orderedCategories
    }

    private var filteredItems: [FAQItem] {
        let categoryFiltered: [FAQItem]
        if selectedCategory == "All" {
            categoryFiltered = items
        } else {
            categoryFiltered = items.filter { $0.category == selectedCategory }
        }

        let trimmedQuery = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty else { return categoryFiltered }

        return categoryFiltered.filter { item in
            item.question.localizedStandardContains(trimmedQuery) ||
            item.answer.localizedStandardContains(trimmedQuery) ||
            item.category.localizedStandardContains(trimmedQuery)
        }
    }

    private var groupedFilteredItems: [(category: String, items: [FAQItem])] {
        categories.compactMap { category in
            guard category != "All" else { return nil }
            let categoryItems = filteredItems.filter { $0.category == category }
            return categoryItems.isEmpty ? nil : (category: category, items: categoryItems)
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                    .frame(width: 46, height: 46)
                    .premiumGlassControl(cornerRadius: 23)
            }
            .buttonStyle(PremiumPressButtonStyle())
            .accessibilityLabel("Close FAQ")

            VStack(alignment: .leading, spacing: 2) {
                Text("Help & FAQ")
                    .font(.system(.title2, weight: .black).width(.compressed))
                    .foregroundStyle(AppPalette.primaryText)
                Text("Answers for safe cleanup")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.mutedText)
            }

            Spacer(minLength: 0)

            Image(systemName: "questionmark.bubble.fill")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 46, height: 46)
                .background(AppPalette.actionGradient, in: .rect(cornerRadius: 18, style: .continuous))
                .shadow(color: AppPalette.acid.opacity(0.24), radius: 14, y: 7)
        }
        .padding(.horizontal, horizontalPadding)
        .padding(.top, 12)
        .padding(.bottom, 12)
        .background(AppPalette.background.opacity(0.82))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(AppPalette.acid.opacity(0.16))
                .frame(height: 1)
        }
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Find answers fast", systemImage: "sparkles")
                .font(.system(.title3, weight: .black).width(.compressed))
                .foregroundStyle(AppPalette.primaryText)

            Text("Learn how scanning, review queues, Recently Deleted, video compression, duplicate contacts, permissions, and privacy work before you clean anything.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                faqPill("No auto-delete", systemImage: "hand.raised.fill")
                faqPill("Recoverable first", systemImage: "trash.slash.fill")
                faqPill("User confirmed", systemImage: "checkmark.seal.fill")
            }
        }
        .padding(18)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(AppPalette.acid.opacity(0.22))
                .frame(width: 168, height: 168)
                .blur(radius: 34)
                .offset(x: 64, y: -76)
        }
        .memoryCard(cornerRadius: 32)
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.headline.weight(.bold))
                .foregroundStyle(AppPalette.acid)

            TextField("Search FAQ", text: $searchText)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppPalette.primaryText)
                .tint(AppPalette.acid)
                .submitLabel(.search)

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(AppPalette.mutedText)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear FAQ search")
            }
        }
        .padding(14)
        .premiumGlassControl(cornerRadius: 22)
    }

    private var categoryChips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(categories, id: \.self) { category in
                    Button {
                        selectedCategory = category
                        expandedItemID = nil
                    } label: {
                        Text(category)
                            .font(.caption.weight(.black))
                            .foregroundStyle(selectedCategory == category ? AppPalette.ink : AppPalette.primaryText)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 9)
                            .background {
                                if selectedCategory == category {
                                    Capsule().fill(AppPalette.actionGradient)
                                } else {
                                    Capsule().fill(AppPalette.elevatedBase.opacity(0.72))
                                }
                            }
                            .overlay {
                                Capsule().stroke(AppPalette.acid.opacity(selectedCategory == category ? 0.32 : 0.18), lineWidth: 1)
                            }
                    }
                    .buttonStyle(PremiumPressButtonStyle())
                }
            }
        }
        .contentMargins(.horizontal, 0)
        .scrollIndicators(.hidden)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: "questionmark.folder.fill")
                .font(.title2.weight(.black))
                .foregroundStyle(AppPalette.acid)
            Text("No FAQ results")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.primaryText)
            Text("Try a different search term or switch back to All categories.")
                .font(.caption.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .lineSpacing(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .memoryCard(cornerRadius: 28)
    }

    private var supportCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Still need help?", systemImage: "lifepreserver.fill")
                .font(.system(.title3, weight: .black).width(.compressed))
                .foregroundStyle(AppPalette.primaryText)

            Text("These actions are ready to connect to the final support channel once it is added.")
                .font(.caption.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .lineSpacing(2)

            VStack(spacing: 10) {
                supportButton(title: "Contact Support", symbol: "envelope.fill", message: "Add the official support email or support center URL to enable Contact Support.")
                supportButton(title: "Report a Problem", symbol: "exclamationmark.bubble.fill", message: "Connect this to your bug-reporting or support flow before release.")
                supportButton(title: "Send Feedback", symbol: "bubble.left.and.bubble.right.fill", message: "Connect this to your feedback channel when the product support flow is finalized.")
            }
        }
        .padding(18)
        .memoryCard(cornerRadius: 30)
    }

    private func faqCategorySection(title: String, items: [FAQItem]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(.title3, weight: .black).width(.compressed))
                .foregroundStyle(AppPalette.primaryText)
                .padding(.horizontal, 2)

            ForEach(items) { item in
                faqRow(item)
            }
        }
    }

    private func faqRow(_ item: FAQItem) -> some View {
        let isExpanded = expandedItemID == item.id

        return VStack(alignment: .leading, spacing: 12) {
            Button {
                withAnimation(.snappy(duration: 0.22)) {
                    expandedItemID = isExpanded ? nil : item.id
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: item.symbol)
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.ink)
                        .frame(width: 42, height: 42)
                        .background(AppPalette.actionGradient, in: .rect(cornerRadius: 15, style: .continuous))
                        .shadow(color: AppPalette.acid.opacity(0.16), radius: 10, y: 5)

                    Text(item.question)
                        .font(.subheadline.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 0)

                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppPalette.acid)
                        .frame(width: 30, height: 30)
                        .background(AppPalette.background.opacity(0.62), in: .circle)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
            }
            .buttonStyle(PremiumPressButtonStyle())

            if isExpanded {
                Text(item.answer)
                    .font(.footnote.weight(.medium))
                    .lineSpacing(4)
                    .foregroundStyle(AppPalette.primaryText.opacity(0.78))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(14)
                    .background(AppPalette.background.opacity(0.70), in: .rect(cornerRadius: 18, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(AppPalette.brightStroke.opacity(0.28), lineWidth: 1)
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(14)
        .premiumGlassControl(cornerRadius: 24)
    }

    private func faqPill(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.caption2.weight(.black))
            .lineLimit(1)
            .minimumScaleFactor(0.70)
            .foregroundStyle(AppPalette.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(AppPalette.actionGradient, in: .capsule)
            .overlay { Capsule().stroke(AppPalette.primaryText.opacity(0.20), lineWidth: 1) }
    }

    private func supportButton(title: String, symbol: String, message: String) -> some View {
        Button {
            supportNotice = message
        } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.acid)
                    .frame(width: 38, height: 38)
                    .background(AppPalette.background.opacity(0.64), in: .rect(cornerRadius: 14, style: .continuous))

                Text(title)
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.acid.opacity(0.86))
            }
            .padding(13)
            .premiumGlassControl(cornerRadius: 22)
        }
        .buttonStyle(PremiumPressButtonStyle())
    }
}
