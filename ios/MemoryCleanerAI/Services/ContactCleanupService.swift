import Contacts
import Foundation

nonisolated enum ContactCleanupService {
    static func currentAccess() -> ContactAccess {
        map(CNContactStore.authorizationStatus(for: .contacts))
    }

    static func requestAccess() async -> ContactAccess {
        do {
            let granted = try await CNContactStore().requestAccess(for: .contacts)
            if granted { return currentAccess() }
            return map(CNContactStore.authorizationStatus(for: .contacts))
        } catch {
            return .denied
        }
    }

    static func scanAllContacts(
        progressHandler: @escaping @MainActor @Sendable (ContactScanProgress) -> Void
    ) async -> ContactScanResult {
        await progressHandler(ContactScanProgress(stage: .readingContacts, scannedCount: 0, totalCount: 0, progress: 0.04))

        return await Task.detached(priority: .userInitiated) {
            let contacts = fetchAllContactInfos { scannedCount in
                if scannedCount == 1 || scannedCount % 80 == 0 {
                    Task { @MainActor in
                        await progressHandler(
                            ContactScanProgress(
                                stage: .readingContacts,
                                scannedCount: scannedCount,
                                totalCount: 0,
                                progress: min(0.28, 0.06 + (Double(scannedCount) / 4_000.0 * 0.22))
                            )
                        )
                    }
                }
            }

            await progressHandler(ContactScanProgress(stage: .findingDuplicateNames, scannedCount: contacts.count, totalCount: contacts.count, progress: 0.34))
            let groupedResult = makeGroupedRecommendations(from: contacts)
            await progressHandler(ContactScanProgress(stage: .matchingPhoneNumbers, scannedCount: contacts.count, totalCount: contacts.count, progress: 0.52))
            await progressHandler(ContactScanProgress(stage: .matchingEmailAddresses, scannedCount: contacts.count, totalCount: contacts.count, progress: 0.66))
            await progressHandler(ContactScanProgress(stage: .preparingMergeRecommendations, scannedCount: contacts.count, totalCount: contacts.count, progress: 0.80))

            let summary = makeSummary(from: contacts, groups: groupedResult.groups)
            await progressHandler(ContactScanProgress(stage: .preparingRecommendations, scannedCount: contacts.count, totalCount: contacts.count, progress: 1.0))

            return ContactScanResult(summary: summary, groups: groupedResult.groups)
        }.value
    }

    static func makeCluster(from result: ContactScanResult, access: ContactAccess) -> CleanerCluster {
        guard access.canRead else {
            return CleanerCluster(
                id: "duplicate-contacts",
                kind: .contacts,
                title: "Duplicate Contacts",
                subtitle: access.displayMessage,
                itemCount: 0,
                reclaimableMB: 0,
                confidence: 0,
                tiles: PhotoTile.makeSet(prefix: "contacts-permission", symbols: ["person.crop.circle.badge.exclamationmark", "gearshape.fill", "lock.fill"], keeperIndex: 0),
                contactGroups: [],
                contactsSummary: .empty
            )
        }

        let groupedContactCount = Set(result.groups.flatMap { group in group.contacts.map(\.contactIdentifier) }).count
        let confidence = result.groups.isEmpty ? 0.0 : 0.94
        return CleanerCluster(
            id: "duplicate-contacts",
            kind: .contacts,
            title: "Duplicate Contacts",
            subtitle: result.groups.isEmpty ? "No duplicate contacts found" : "\(result.groups.count) duplicate contact groups found",
            itemCount: groupedContactCount,
            reclaimableMB: 0,
            confidence: confidence,
            tiles: PhotoTile.makeSet(prefix: "contacts", symbols: ["person.2.fill", "phone.fill", "envelope.fill", "person.crop.circle.badge.checkmark", "checkmark.shield.fill"], keeperIndex: 3),
            contactGroups: result.groups,
            contactsSummary: result.summary
        )
    }

    private static func fetchAllContactInfos(progress: @escaping @Sendable (Int) -> Void) -> [ContactInfo] {
        let keys: [CNKeyDescriptor] = [
            CNContactIdentifierKey as CNKeyDescriptor,
            CNContactGivenNameKey as CNKeyDescriptor,
            CNContactMiddleNameKey as CNKeyDescriptor,
            CNContactFamilyNameKey as CNKeyDescriptor,
            CNContactNicknameKey as CNKeyDescriptor,
            CNContactOrganizationNameKey as CNKeyDescriptor,
            CNContactJobTitleKey as CNKeyDescriptor,
            CNContactPhoneNumbersKey as CNKeyDescriptor,
            CNContactEmailAddressesKey as CNKeyDescriptor,
            CNContactPostalAddressesKey as CNKeyDescriptor,
            CNContactBirthdayKey as CNKeyDescriptor,
            CNContactUrlAddressesKey as CNKeyDescriptor,
            CNContactSocialProfilesKey as CNKeyDescriptor,
            CNContactImageDataAvailableKey as CNKeyDescriptor
        ]
        let request = CNContactFetchRequest(keysToFetch: keys)
        request.unifyResults = false
        request.sortOrder = .userDefault

        var infos: [ContactInfo] = []
        infos.reserveCapacity(1_000)

        do {
            try CNContactStore().enumerateContacts(with: request) { contact, _ in
                infos.append(ContactInfo(contact: contact))
                progress(infos.count)
            }
        } catch {
            return infos
        }

        return infos
    }

    private static func makeGroupedRecommendations(from contacts: [ContactInfo]) -> ContactGroupedRecommendationResult {
        var groups: [ContactCleanupGroup] = []
        var consumedIdentifiers = Set<String>()

        appendDuplicateGroups(
            to: &groups,
            contacts: contacts,
            consumedIdentifiers: &consumedIdentifiers,
            valueProvider: { $0.phoneNumbers },
            idPrefix: "same-number",
            reasonBadge: "Same Number",
            titleMode: .duplicates,
            suggestedAction: "Merge duplicates",
            confidence: 0.98
        )

        appendDuplicateGroups(
            to: &groups,
            contacts: contacts,
            consumedIdentifiers: &consumedIdentifiers,
            valueProvider: { $0.emailAddresses },
            idPrefix: "same-email",
            reasonBadge: "Same Email",
            titleMode: .duplicates,
            suggestedAction: "Merge duplicates",
            confidence: 0.97
        )

        appendDuplicateGroups(
            to: &groups,
            contacts: contacts,
            consumedIdentifiers: &consumedIdentifiers,
            valueProvider: { $0.normalizedName.isEmpty ? [] : [$0.normalizedName] },
            idPrefix: "same-name",
            reasonBadge: "Same Name",
            titleMode: .duplicates,
            suggestedAction: "Merge duplicates",
            confidence: 0.90
        )

        let similarGroups = similarNameGroups(from: contacts, excluding: consumedIdentifiers)
        for (index, rawGroup) in similarGroups.enumerated() {
            let group = makeCleanupGroup(
                rawGroup,
                id: "similar-name-\(index)-\(rawGroup.map(\.identifier).joined(separator: "-"))".stableIdentifier,
                reasonBadge: "Similar Name",
                titleMode: .similar,
                suggestedAction: "Merge duplicates",
                confidence: 0.84
            )
            groups.append(group)
            consumedIdentifiers.formUnion(rawGroup.map(\.identifier))
        }

        return ContactGroupedRecommendationResult(groups: groups.sorted(by: contactGroupSort))
    }

    private static func appendDuplicateGroups(
        to groups: inout [ContactCleanupGroup],
        contacts: [ContactInfo],
        consumedIdentifiers: inout Set<String>,
        valueProvider: (ContactInfo) -> [String],
        idPrefix: String,
        reasonBadge: String,
        titleMode: ContactGroupTitleMode,
        suggestedAction: String,
        confidence: Double
    ) {
        let pairs = contacts.flatMap { contact in
            valueProvider(contact).map { value in ContactValuePair(value: value, contact: contact) }
        }
        let grouped = Dictionary(grouping: pairs, by: \.value)
        var localIndex = 0

        for valueGroup in grouped.values where valueGroup.count >= 2 {
            let uniqueContacts = uniqueContacts(from: valueGroup.map(\.contact))
                .filter { !consumedIdentifiers.contains($0.identifier) }
            guard uniqueContacts.count >= 2 else { continue }

            let group = makeCleanupGroup(
                uniqueContacts,
                id: "\(idPrefix)-\(localIndex)-\(valueGroup.first?.value ?? "match")".stableIdentifier,
                reasonBadge: reasonBadge,
                titleMode: titleMode,
                suggestedAction: suggestedAction,
                confidence: confidence
            )
            groups.append(group)
            consumedIdentifiers.formUnion(uniqueContacts.map(\.identifier))
            localIndex += 1
        }
    }

    private static func similarNameGroups(from contacts: [ContactInfo], excluding consumedIdentifiers: Set<String>) -> [[ContactInfo]] {
        let namedContacts = contacts.filter { !$0.normalizedName.isEmpty && !consumedIdentifiers.contains($0.identifier) }
        let buckets = Dictionary(grouping: namedContacts) { contact in
            String(contact.normalizedName.prefix(1)) + "-" + String(contact.normalizedName.count / 3)
        }
        var groups: [[ContactInfo]] = []
        var usedIdentifiers = Set<String>()

        for bucket in buckets.values where bucket.count >= 2 {
            for contact in bucket where !usedIdentifiers.contains(contact.identifier) {
                let matches = bucket.filter { candidate in
                    candidate.identifier != contact.identifier &&
                    !usedIdentifiers.contains(candidate.identifier) &&
                    abs(candidate.normalizedName.count - contact.normalizedName.count) <= 3 &&
                    levenshteinDistance(candidate.normalizedName, contact.normalizedName, maxDistance: 2) <= 2 &&
                    contact.hasMatchingContactSignal(with: candidate)
                }
                guard !matches.isEmpty else { continue }
                let group = uniqueContacts(from: [contact] + matches)
                groups.append(group)
                usedIdentifiers.formUnion(group.map(\.identifier))
            }
        }

        return groups
    }

    private static func makeCleanupGroup(
        _ rawContacts: [ContactInfo],
        id: String,
        reasonBadge: String,
        titleMode: ContactGroupTitleMode,
        suggestedAction: String,
        confidence: Double
    ) -> ContactCleanupGroup {
        let uniqueMembers = uniqueContacts(from: rawContacts)
        let keeper = titleMode.usesKeeper ? recommendedKeeper(from: uniqueMembers) : nil
        let sortedMembers = uniqueMembers.sorted { lhs, rhs in
            if lhs.identifier == keeper?.identifier { return true }
            if rhs.identifier == keeper?.identifier { return false }
            return lhs.qualityScore > rhs.qualityScore
        }
        let items = sortedMembers.map { contact in
            makeCleanupItem(
                from: contact,
                isKeeper: contact.identifier == keeper?.identifier,
                reasonBadge: reasonBadge,
                suggestedAction: suggestedAction,
                titleMode: titleMode
            )
        }

        return ContactCleanupGroup(
            id: id,
            title: title(for: titleMode, count: items.count),
            subtitle: subtitle(for: titleMode, count: items.count, keeper: keeper),
            contacts: items,
            recommendedKeeperID: keeper?.identifier,
            suggestedAction: suggestedAction,
            confidence: confidence
        )
    }

    private static func makeCleanupItem(
        from contact: ContactInfo,
        isKeeper: Bool,
        reasonBadge: String,
        suggestedAction: String,
        titleMode: ContactGroupTitleMode
    ) -> ContactCleanupItem {
        var badges = contact.badges
        if !badges.contains(reasonBadge) { badges.insert(reasonBadge, at: 0) }
        if isKeeper { badges.insert("Recommended Main Contact", at: 0) }

        return ContactCleanupItem(
            id: "\(titleMode.rawValue)-\(contact.identifier)".stableIdentifier,
            contactIdentifier: contact.identifier,
            displayName: contact.displayName,
            initials: contact.initials,
            phoneNumber: contact.displayPhoneNumber,
            emailAddress: contact.displayEmailAddress,
            organization: contact.organizationDisplay,
            detailFields: contact.detailFields,
            mergePreviewFields: contact.mergePreviewFields,
            qualityScore: contact.qualityScore,
            isKeeper: isKeeper,
            isProtected: false,
            badges: Array(badges.prefix(4)),
            cleanupAction: isKeeper ? "Keep best contact" : suggestedAction
        )
    }

    private static func recommendedKeeper(from contacts: [ContactInfo]) -> ContactInfo? {
        contacts.max { lhs, rhs in
            if lhs.qualityScore == rhs.qualityScore { return lhs.displayName < rhs.displayName }
            return lhs.qualityScore < rhs.qualityScore
        }
    }

    private static func makeSummary(from contacts: [ContactInfo], groups: [ContactCleanupGroup]) -> ContactsScanSummary {
        let duplicateGroups = groups.filter { $0.recommendedKeeperID != nil }.count
        let recommendedMergeCount = groups
            .filter { $0.recommendedKeeperID != nil }
            .reduce(0) { $0 + $1.selectedCleanupCount }
        let duplicateContactIdentifiers = Set(groups.flatMap { group in group.contacts.map(\.contactIdentifier) })
        let duplicateContacts = contacts.filter { duplicateContactIdentifiers.contains($0.identifier) }
        let incompleteCount = duplicateContacts.filter { $0.isIncomplete && !$0.isEmpty }.count
        let emptyCount = duplicateContacts.filter(\.isEmpty).count
        let cleanupActions = groups.reduce(0) { $0 + $1.selectedCleanupCount }

        return ContactsScanSummary(
            duplicateGroupCount: duplicateGroups,
            contactsReviewed: contacts.count,
            recommendedMergeCount: recommendedMergeCount,
            incompleteContactCount: incompleteCount,
            emptyContactCount: emptyCount,
            cleanupActionCount: cleanupActions
        )
    }

    private static func title(for mode: ContactGroupTitleMode, count: Int) -> String {
        switch mode {
        case .duplicates:
            "\(count) Duplicates"
        case .similar:
            "\(count) Similar Contacts"
        case .incomplete:
            "\(count) Duplicates"
        case .empty:
            "\(count) Duplicates"
        }
    }

    private static func subtitle(for mode: ContactGroupTitleMode, count: Int, keeper: ContactInfo?) -> String {
        switch mode {
        case .duplicates:
            keeper == nil ? "Review matching contact cards" : "Best contact recommended, duplicates selected"
        case .similar:
            "Similar name with matching phone, email, or company"
        case .incomplete:
            "Duplicate contact cards with missing fields"
        case .empty:
            "Duplicate contact cards with no useful information"
        }
    }

    private static func uniqueContacts(from contacts: [ContactInfo]) -> [ContactInfo] {
        Array(Dictionary(grouping: contacts, by: \.identifier).values.compactMap(\.first))
    }

    private static func contactGroupSort(_ lhs: ContactCleanupGroup, _ rhs: ContactCleanupGroup) -> Bool {
        if lhs.selectedCleanupCount == rhs.selectedCleanupCount { return lhs.contacts.count > rhs.contacts.count }
        return lhs.selectedCleanupCount > rhs.selectedCleanupCount
    }

    private static func levenshteinDistance(_ lhs: String, _ rhs: String, maxDistance: Int) -> Int {
        if lhs == rhs { return 0 }
        if abs(lhs.count - rhs.count) > maxDistance { return maxDistance + 1 }

        let lhsCharacters = Array(lhs)
        let rhsCharacters = Array(rhs)
        var previous = Array(0...rhsCharacters.count)
        var current = Array(repeating: 0, count: rhsCharacters.count + 1)

        for lhsIndex in 1...lhsCharacters.count {
            current[0] = lhsIndex
            var rowMinimum = current[0]
            for rhsIndex in 1...rhsCharacters.count {
                let cost = lhsCharacters[lhsIndex - 1] == rhsCharacters[rhsIndex - 1] ? 0 : 1
                current[rhsIndex] = min(
                    previous[rhsIndex] + 1,
                    current[rhsIndex - 1] + 1,
                    previous[rhsIndex - 1] + cost
                )
                rowMinimum = min(rowMinimum, current[rhsIndex])
            }
            if rowMinimum > maxDistance { return maxDistance + 1 }
            swap(&previous, &current)
        }

        return previous[rhsCharacters.count]
    }

    fileprivate static func normalizeName(parts: [String]) -> String {
        parts
            .joined(separator: " ")
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    fileprivate static func normalizePhone(_ phoneNumber: String) -> String {
        let digits = phoneNumber.filter(\.isNumber)
        if digits.count > 10 { return String(digits.suffix(10)) }
        return digits
    }

    fileprivate static func normalizeEmail(_ emailAddress: String) -> String {
        emailAddress.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private static func map(_ status: CNAuthorizationStatus) -> ContactAccess {
        switch status {
        case .notDetermined:
            .notDetermined
        case .restricted:
            .restricted
        case .denied:
            .denied
        case .authorized:
            .authorized
        case .limited:
            .limited
        @unknown default:
            .unknown
        }
    }
}

nonisolated struct ContactScanResult: Sendable {
    let summary: ContactsScanSummary
    let groups: [ContactCleanupGroup]
}

nonisolated struct ContactScanProgress: Sendable {
    let stage: ContactScanStage
    let scannedCount: Int
    let totalCount: Int
    let progress: Double
}

nonisolated enum ContactScanStage: String, Sendable {
    case readingContacts = "Reading contacts"
    case findingDuplicateNames = "Finding duplicate names"
    case matchingPhoneNumbers = "Matching phone numbers"
    case matchingEmailAddresses = "Matching email addresses"
    case preparingMergeRecommendations = "Preparing merge recommendations"
    case preparingRecommendations = "Preparing cleanup recommendations"
}

nonisolated private enum ContactGroupTitleMode: String, Sendable {
    case duplicates
    case similar
    case incomplete
    case empty

    var usesKeeper: Bool {
        self == .duplicates || self == .similar
    }
}

nonisolated private struct ContactValuePair: Sendable {
    let value: String
    let contact: ContactInfo
}

nonisolated private struct ContactGroupedRecommendationResult: Sendable {
    let groups: [ContactCleanupGroup]
}

nonisolated private struct ContactInfo: Hashable, Sendable {
    let identifier: String
    let displayName: String
    let initials: String
    let normalizedName: String
    let phoneNumbers: [String]
    let emailAddresses: [String]
    let displayPhoneNumber: String?
    let displayEmailAddress: String?
    let organizationName: String
    let jobTitle: String
    let postalAddressCount: Int
    let birthdayText: String?
    let websiteCount: Int
    let socialProfileCount: Int
    let hasAvatar: Bool

    init(contact: CNContact) {
        let nameParts = [contact.givenName, contact.middleName, contact.familyName, contact.nickname]
        let normalizedName = ContactCleanupService.normalizeName(parts: nameParts)
        let fullName = [contact.givenName, contact.middleName, contact.familyName]
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .joined(separator: " ")
        let fallbackName = contact.nickname.isEmpty ? contact.organizationName : contact.nickname
        let displayName = fullName.isEmpty ? fallbackName : fullName
        let normalizedPhones = contact.phoneNumbers
            .map { ContactCleanupService.normalizePhone($0.value.stringValue) }
            .filter { !$0.isEmpty }
        let normalizedEmails = contact.emailAddresses
            .map { ContactCleanupService.normalizeEmail(String($0.value)) }
            .filter { !$0.isEmpty }

        self.identifier = contact.identifier
        self.displayName = displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Unnamed Contact" : displayName
        self.initials = ContactInfo.makeInitials(from: displayName.isEmpty ? fallbackName : displayName)
        self.normalizedName = normalizedName
        self.phoneNumbers = Array(Set(normalizedPhones)).sorted()
        self.emailAddresses = Array(Set(normalizedEmails)).sorted()
        self.displayPhoneNumber = contact.phoneNumbers.first?.value.stringValue
        self.displayEmailAddress = contact.emailAddresses.first.map { String($0.value) }
        self.organizationName = contact.organizationName
        self.jobTitle = contact.jobTitle
        self.postalAddressCount = contact.postalAddresses.count
        self.birthdayText = ContactInfo.birthdayText(from: contact.birthday)
        self.websiteCount = contact.urlAddresses.count
        self.socialProfileCount = contact.socialProfiles.count
        self.hasAvatar = contact.imageDataAvailable
    }

    var isEmpty: Bool {
        normalizedName.isEmpty && phoneNumbers.isEmpty && emailAddresses.isEmpty && organizationName.isEmpty && jobTitle.isEmpty
    }

    var isIncomplete: Bool {
        normalizedName.isEmpty || phoneNumbers.isEmpty || emailAddresses.isEmpty
    }

    var organizationDisplay: String? {
        if !organizationName.isEmpty && !jobTitle.isEmpty { return "\(jobTitle), \(organizationName)" }
        if !organizationName.isEmpty { return organizationName }
        if !jobTitle.isEmpty { return jobTitle }
        return nil
    }

    var detailFields: [String] {
        var fields: [String] = []
        if !phoneNumbers.isEmpty { fields.append("\(phoneNumbers.count) phone") }
        if !emailAddresses.isEmpty { fields.append("\(emailAddresses.count) email") }
        if !organizationName.isEmpty { fields.append("Company") }
        if !jobTitle.isEmpty { fields.append("Job title") }
        if postalAddressCount > 0 { fields.append("\(postalAddressCount) address") }
        if birthdayText != nil { fields.append("Birthday") }
        if websiteCount > 0 { fields.append("\(websiteCount) website") }
        if socialProfileCount > 0 { fields.append("\(socialProfileCount) social") }
        if hasAvatar { fields.append("Photo") }
        return fields
    }

    var mergePreviewFields: [String] {
        var fields: [String] = []
        fields.append("Name: \(displayName)")
        if let displayPhoneNumber { fields.append("Phone: \(displayPhoneNumber)") }
        if let displayEmailAddress { fields.append("Email: \(displayEmailAddress)") }
        if let organizationDisplay { fields.append("Work: \(organizationDisplay)") }
        if postalAddressCount > 0 { fields.append("Addresses: \(postalAddressCount)") }
        if let birthdayText { fields.append("Birthday: \(birthdayText)") }
        if websiteCount > 0 { fields.append("Websites: \(websiteCount)") }
        if socialProfileCount > 0 { fields.append("Social profiles: \(socialProfileCount)") }
        return fields
    }

    var badges: [String] {
        var output: [String] = []
        output.append("Duplicate Contact")
        if normalizedName.isEmpty { output.append("Missing Name") }
        if phoneNumbers.isEmpty { output.append("Missing Phone") }
        if emailAddresses.isEmpty { output.append("Missing Email") }
        if hasAvatar { output.append("Photo") }
        if !organizationName.isEmpty { output.append("Company") }
        return output
    }

    var qualityScore: Int {
        let nameScore = normalizedName.isEmpty ? 0 : 24
        let phoneScore = phoneNumbers.isEmpty ? 0 : min(24, 16 + (phoneNumbers.count * 4))
        let emailScore = emailAddresses.isEmpty ? 0 : min(22, 14 + (emailAddresses.count * 4))
        let avatarScore = hasAvatar ? 8 : 0
        let workScore = (!organizationName.isEmpty || !jobTitle.isEmpty) ? 8 : 0
        let addressScore = min(8, postalAddressCount * 4)
        let extendedScore = min(6, (websiteCount + socialProfileCount) * 2) + (birthdayText == nil ? 0 : 3)
        return min(100, max(12, 22 + nameScore + phoneScore + emailScore + avatarScore + workScore + addressScore + extendedScore))
    }

    func hasMatchingContactSignal(with other: ContactInfo) -> Bool {
        if !phoneNumbers.isEmpty && !Set(phoneNumbers).isDisjoint(with: Set(other.phoneNumbers)) { return true }
        if !emailAddresses.isEmpty && !Set(emailAddresses).isDisjoint(with: Set(other.emailAddresses)) { return true }
        if !organizationName.isEmpty && organizationName.caseInsensitiveCompare(other.organizationName) == .orderedSame { return true }
        return false
    }

    private static func birthdayText(from components: DateComponents?) -> String? {
        guard let components else { return nil }
        let month = components.month.map(String.init) ?? "--"
        let day = components.day.map(String.init) ?? "--"
        if let year = components.year { return "\(month)/\(day)/\(year)" }
        return "\(month)/\(day)"
    }

    private static func makeInitials(from name: String) -> String {
        let components = name
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        let initials = components.prefix(2).compactMap { $0.first }.map(String.init).joined()
        return initials.isEmpty ? "?" : initials.uppercased()
    }
}

nonisolated private extension String {
    var stableIdentifier: String {
        self
            .unicodeScalars
            .map { scalar in
                CharacterSet.alphanumerics.contains(scalar) ? String(scalar) : "-"
            }
            .joined()
    }
}
