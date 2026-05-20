import Foundation

nonisolated enum ReviewSortOption: String, CaseIterable, Identifiable, Sendable {
    case appRecommendations
    case dateNewest
    case dateOldest
    case sizeLargest
    case sizeSmallest
    case location
    case selectedFirst
    case keepRecommendationsFirst
    case favoritesFirst
    case confidenceHighest
    case durationLongest
    case durationShortest
    case resolution
    case compressionSavingsHighest
    case screenRecordingsFirst
    case category
    case extremelyHighConfidenceFirst
    case largestGroupsFirst
    case largestSavingsFirst
    case oldCapturesFirst
    case receiptsFirst
    case confirmationsFirst
    case blurWorstFirst
    case focusLowestFirst
    case nameAZ
    case nameZA
    case duplicatesMost
    case mostCompleteFirst
    case missingInformationFirst
    case samePhoneNumber
    case sameEmailAddress
    case needsReview
    case sourceAccount

    var id: String { rawValue }

    static func options(for kind: ClusterKind) -> [ReviewSortOption] {
        switch kind {
        case .contacts:
            return [
                .appRecommendations,
                .confidenceHighest,
                .nameAZ,
                .nameZA,
                .duplicatesMost,
                .mostCompleteFirst,
                .missingInformationFirst,
                .samePhoneNumber,
                .sameEmailAddress,
                .needsReview,
                .sourceAccount,
                .selectedFirst
            ]
        case .videos, .screenRecordings, .proResVideos, .allVideos, .compressedVideos:
            return [
                .appRecommendations,
                .dateNewest,
                .dateOldest,
                .sizeLargest,
                .sizeSmallest,
                .durationLongest,
                .durationShortest,
                .location,
                .resolution,
                .compressionSavingsHighest,
                .selectedFirst,
                .screenRecordingsFirst
            ]
        case .selfies, .livePhotos, .bursts, .screenshots, .animated, .rawPhotos:
            return [
                .appRecommendations,
                .dateNewest,
                .dateOldest,
                .sizeLargest,
                .sizeSmallest,
                .category,
                .oldCapturesFirst,
                .receiptsFirst,
                .confirmationsFirst,
                .location,
                .selectedFirst,
                .confidenceHighest
            ]
        case .similar:
            return [
                .appRecommendations,
                .dateNewest,
                .dateOldest,
                .sizeLargest,
                .sizeSmallest,
                .location,
                .confidenceHighest,
                .extremelyHighConfidenceFirst,
                .largestGroupsFirst,
                .largestSavingsFirst,
                .selectedFirst,
                .keepRecommendationsFirst,
                .favoritesFirst
            ]
        case .blurry:
            return [
                .appRecommendations,
                .dateNewest,
                .dateOldest,
                .sizeLargest,
                .sizeSmallest,
                .location,
                .confidenceHighest,
                .blurWorstFirst,
                .focusLowestFirst,
                .selectedFirst,
                .favoritesFirst
            ]
        case .duplicates:
            return [
                .appRecommendations,
                .dateNewest,
                .dateOldest,
                .sizeLargest,
                .sizeSmallest,
                .location,
                .confidenceHighest,
                .largestGroupsFirst,
                .largestSavingsFirst,
                .selectedFirst,
                .keepRecommendationsFirst,
                .favoritesFirst
            ]
        }
    }

    func title(for kind: ClusterKind) -> String {
        switch self {
        case .appRecommendations:
            return "App Recommendations"
        case .dateNewest:
            return kind == .screenshots ? "Date Captured — Newest First" : "Date Recorded — Newest First"
        case .dateOldest:
            return kind == .screenshots ? "Date Captured — Oldest First" : "Date Recorded — Oldest First"
        case .sizeLargest:
            return "Storage Size — Largest First"
        case .sizeSmallest:
            return "Storage Size — Smallest First"
        case .location:
            return "Location"
        case .selectedFirst:
            if kind == .videos || kind == .compressedVideos { return "Selected for Cleanup First" }
            if kind == .contacts { return "Selected for Merge First" }
            return "Selected for Deletion First"
        case .keepRecommendationsFirst:
            return "Keep Recommendations First"
        case .favoritesFirst:
            return "Favorites First"
        case .confidenceHighest:
            return kind == .contacts ? "Duplicate Confidence — Highest First" : "Confidence — Highest First"
        case .durationLongest:
            return "Duration — Longest First"
        case .durationShortest:
            return "Duration — Shortest First"
        case .resolution:
            return "Resolution"
        case .compressionSavingsHighest:
            return "Compression Savings — Highest First"
        case .screenRecordingsFirst:
            return "Screen Recordings First"
        case .category:
            return "Category"
        case .extremelyHighConfidenceFirst:
            return "Extremely High Confidence First"
        case .largestGroupsFirst:
            return kind == .duplicates ? "Largest Duplicate Groups First" : "Largest Similar Groups First"
        case .largestSavingsFirst:
            return "Largest Storage Savings First"
        case .oldCapturesFirst:
            return "Old Captures First"
        case .receiptsFirst:
            return "Receipts First"
        case .confirmationsFirst:
            return "Confirmations First"
        case .blurWorstFirst:
            return "Blur Level — Worst First"
        case .focusLowestFirst:
            return "Focus Quality — Lowest First"
        case .nameAZ:
            return "Name — A to Z"
        case .nameZA:
            return "Name — Z to A"
        case .duplicatesMost:
            return "Number of Duplicates — Most First"
        case .mostCompleteFirst:
            return "Most Complete Contact First"
        case .missingInformationFirst:
            return "Missing Information First"
        case .samePhoneNumber:
            return "Same Phone Number"
        case .sameEmailAddress:
            return "Same Email Address"
        case .needsReview:
            return "Needs Review"
        case .sourceAccount:
            return "Contact Source / Account"
        }
    }

    func shortTitle(for kind: ClusterKind) -> String {
        switch self {
        case .appRecommendations:
            return "Recommended"
        case .dateNewest:
            return "Newest"
        case .dateOldest:
            return "Oldest"
        case .sizeLargest:
            return "Largest"
        case .sizeSmallest:
            return "Smallest"
        case .location:
            return "Location"
        case .selectedFirst:
            return kind == .contacts ? "Selected Merge" : "Selected"
        case .keepRecommendationsFirst:
            return "Keep First"
        case .favoritesFirst:
            return "Favorites"
        case .confidenceHighest:
            return "Confidence"
        case .durationLongest:
            return "Longest"
        case .durationShortest:
            return "Shortest"
        case .resolution:
            return "Resolution"
        case .compressionSavingsHighest:
            return "Savings"
        case .screenRecordingsFirst:
            return "Recordings"
        case .category:
            return "Category"
        case .extremelyHighConfidenceFirst:
            return "Extreme Confidence"
        case .largestGroupsFirst:
            return "Largest Groups"
        case .largestSavingsFirst:
            return "Top Savings"
        case .oldCapturesFirst:
            return "Old Captures"
        case .receiptsFirst:
            return "Receipts"
        case .confirmationsFirst:
            return "Confirmations"
        case .blurWorstFirst:
            return "Worst Blur"
        case .focusLowestFirst:
            return "Lowest Focus"
        case .nameAZ:
            return "A–Z"
        case .nameZA:
            return "Z–A"
        case .duplicatesMost:
            return "Most Duplicates"
        case .mostCompleteFirst:
            return "Most Complete"
        case .missingInformationFirst:
            return "Missing Info"
        case .samePhoneNumber:
            return "Same Phone"
        case .sameEmailAddress:
            return "Same Email"
        case .needsReview:
            return "Needs Review"
        case .sourceAccount:
            return "Source"
        }
    }

    func description(for kind: ClusterKind) -> String {
        switch self {
        case .appRecommendations:
            if kind == .contacts { return "Shows the strongest duplicate merge candidates first." }
            if kind == .videos { return "Prioritizes videos with the best cleanup or compression opportunity." }
            if kind == .compressedVideos { return "Prioritizes videos compressed by Memory Cleaner AI for follow-up review." }
            return "Prioritizes the items Memory Cleaner AI recommends reviewing first."
        case .dateNewest:
            return "Uses recorded or captured date when available, newest first."
        case .dateOldest:
            return "Uses recorded or captured date when available, oldest first."
        case .sizeLargest:
            return "Places the largest items or groups at the top."
        case .sizeSmallest:
            return "Places smaller items or groups at the top."
        case .location:
            return "Shows items with location data first; unavailable locations stay visible."
        case .selectedFirst:
            return "Keeps your current selections at the top without changing them."
        case .keepRecommendationsFirst:
            return "Highlights groups with protected keep recommendations first."
        case .favoritesFirst:
            return "Places favorite or protected media first for manual review."
        case .confidenceHighest:
            return "Shows the highest-confidence cleanup recommendations first."
        case .durationLongest:
            return "Places the longest videos at the top."
        case .durationShortest:
            return "Places the shortest videos at the top."
        case .resolution:
            return "Groups higher-resolution videos such as 4K ahead of lower resolution clips."
        case .compressionSavingsHighest:
            return "Shows videos with the largest estimated compression savings first."
        case .screenRecordingsFirst:
            return "Moves screen recordings to the top for faster review."
        case .category:
            return "Groups screenshot types such as receipts, confirmations, old captures, and apps."
        case .extremelyHighConfidenceFirst:
            return "Moves visually similar groups with the strongest same-moment confidence to the top."
        case .largestGroupsFirst:
            return "Shows review groups with the most photos first."
        case .largestSavingsFirst:
            return "Shows groups with the largest estimated storage savings first."
        case .oldCapturesFirst:
            return "Moves old screenshots and captures likely safe to review to the top."
        case .receiptsFirst:
            return "Moves receipt screenshots to the top when detected."
        case .confirmationsFirst:
            return "Moves confirmation, booking, payment, and delivery screenshots to the top."
        case .blurWorstFirst:
            return "Shows the blurriest and lowest-quality photos first."
        case .focusLowestFirst:
            return "Prioritizes photos with the lowest focus quality score."
        case .nameAZ:
            return "Sorts duplicate contact groups alphabetically by primary name."
        case .nameZA:
            return "Sorts duplicate contact groups reverse alphabetically by primary name."
        case .duplicatesMost:
            return "Shows groups with the most duplicate contact cards first."
        case .mostCompleteFirst:
            return "Prioritizes groups with the most complete recommended contact."
        case .missingInformationFirst:
            return "Moves duplicate groups with missing fields higher for merge review."
        case .samePhoneNumber:
            return "Prioritizes duplicate groups matched by shared phone numbers."
        case .sameEmailAddress:
            return "Prioritizes duplicate groups matched by shared email addresses."
        case .needsReview:
            return "Moves lower-confidence or conflicting contact groups higher for careful review."
        case .sourceAccount:
            return "Groups or sorts contacts by available source account details when available."
        }
    }
}
