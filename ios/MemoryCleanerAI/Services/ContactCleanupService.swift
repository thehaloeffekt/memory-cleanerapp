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

    static func mergeContacts(sourceIdentifiers: [String]) async throws -> ContactMergeOperationResult {
        let uniqueIdentifiers = Array(NSOrderedSet(array: sourceIdentifiers).compactMap { $0 as? String })
        guard uniqueIdentifiers.count >= 2 else { throw ContactMutationError.notEnoughContacts }
        guard currentAccess().canRead else { throw ContactMutationError.permissionDenied }

        return try await Task.detached(priority: .userInitiated) {
            let store = CNContactStore()
            let sourceContacts = try fetchContacts(with: uniqueIdentifiers, store: store, includeNotes: true)
            guard sourceContacts.count >= 2 else { throw ContactMutationError.notEnoughContacts }

            let primaryContact = sourceContacts.max { lhs, rhs in
                contactQualityScore(lhs) < contactQualityScore(rhs)
            } ?? sourceContacts[0]
            guard let mergedContact = primaryContact.mutableCopy() as? CNMutableContact else {
                throw ContactMutationError.systemFailure
            }

            applyMergedValues(from: sourceContacts, to: mergedContact)

            let saveRequest = CNSaveRequest()
            saveRequest.transactionAuthor = "Memory Cleaner AI"
            saveRequest.update(mergedContact)

            for duplicate in sourceContacts where duplicate.identifier != primaryContact.identifier {
                guard let mutableDuplicate = duplicate.mutableCopy() as? CNMutableContact else { continue }
                saveRequest.delete(mutableDuplicate)
            }

            #if DEBUG
            print("[ContactsMerge] merging \(sourceContacts.count) contacts into \(primaryContact.identifier); deleting \(max(0, sourceContacts.count - 1)) duplicates")
            #endif

            do {
                try store.execute(saveRequest)
            } catch {
                #if DEBUG
                print("[ContactsMerge] merge failed: \(error.localizedDescription)")
                #endif
                throw ContactMutationError.saveFailed(error.localizedDescription)
            }

            return ContactMergeOperationResult(
                mergedContactIdentifier: primaryContact.identifier,
                removedContactIdentifiers: Set(sourceContacts.map(\.identifier).filter { $0 != primaryContact.identifier })
            )
        }.value
    }

    static func deleteContact(identifier: String) async throws -> ContactDeleteOperationResult {
        guard !identifier.isEmpty else { throw ContactMutationError.notEnoughContacts }
        guard currentAccess().canRead else { throw ContactMutationError.permissionDenied }

        return try await Task.detached(priority: .userInitiated) {
            let store = CNContactStore()
            let contacts = try fetchContacts(with: [identifier], store: store, includeNotes: false)
            guard let contact = contacts.first, let mutableContact = contact.mutableCopy() as? CNMutableContact else {
                throw ContactMutationError.contactNotFound
            }

            let saveRequest = CNSaveRequest()
            saveRequest.transactionAuthor = "Memory Cleaner AI"
            saveRequest.delete(mutableContact)

            #if DEBUG
            print("[ContactsDelete] deleting contact \(identifier)")
            #endif

            do {
                try store.execute(saveRequest)
            } catch {
                #if DEBUG
                print("[ContactsDelete] delete failed: \(error.localizedDescription)")
                #endif
                throw ContactMutationError.saveFailed(error.localizedDescription)
            }

            return ContactDeleteOperationResult(deletedContactIdentifier: identifier)
        }.value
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

    private static func fetchContacts(with identifiers: [String], store: CNContactStore, includeNotes: Bool) throws -> [CNContact] {
        var requestedIdentifiers = Set(identifiers)
        var contacts: [CNContact] = []
        let request = CNContactFetchRequest(keysToFetch: mutationKeys(includeNotes: includeNotes))
        request.unifyResults = false
        request.sortOrder = .none

        do {
            try store.enumerateContacts(with: request) { contact, stop in
                if requestedIdentifiers.contains(contact.identifier) {
                    contacts.append(contact)
                    requestedIdentifiers.remove(contact.identifier)
                    if requestedIdentifiers.isEmpty { stop.pointee = true }
                }
            }
        } catch {
            if includeNotes {
                return try fetchContacts(with: identifiers, store: store, includeNotes: false)
            }
            throw ContactMutationError.fetchFailed(error.localizedDescription)
        }

        return contacts.sorted { lhs, rhs in
            guard let lhsIndex = identifiers.firstIndex(of: lhs.identifier), let rhsIndex = identifiers.firstIndex(of: rhs.identifier) else {
                return lhs.identifier < rhs.identifier
            }
            return lhsIndex < rhsIndex
        }
    }

    private static func mutationKeys(includeNotes: Bool) -> [CNKeyDescriptor] {
        var keys: [CNKeyDescriptor] = [
            CNContactIdentifierKey as CNKeyDescriptor,
            CNContactGivenNameKey as CNKeyDescriptor,
            CNContactMiddleNameKey as CNKeyDescriptor,
            CNContactFamilyNameKey as CNKeyDescriptor,
            CNContactNicknameKey as CNKeyDescriptor,
            CNContactOrganizationNameKey as CNKeyDescriptor,
            CNContactJobTitleKey as CNKeyDescriptor,
            CNContactDepartmentNameKey as CNKeyDescriptor,
            CNContactPhoneNumbersKey as CNKeyDescriptor,
            CNContactEmailAddressesKey as CNKeyDescriptor,
            CNContactPostalAddressesKey as CNKeyDescriptor,
            CNContactBirthdayKey as CNKeyDescriptor,
            CNContactDatesKey as CNKeyDescriptor,
            CNContactUrlAddressesKey as CNKeyDescriptor,
            CNContactSocialProfilesKey as CNKeyDescriptor,
            CNContactImageDataAvailableKey as CNKeyDescriptor,
            CNContactThumbnailImageDataKey as CNKeyDescriptor,
            CNContactImageDataKey as CNKeyDescriptor
        ]
        if includeNotes {
            keys.append(CNContactNoteKey as CNKeyDescriptor)
        }
        return keys
    }

    private static func applyMergedValues(from contacts: [CNContact], to mergedContact: CNMutableContact) {
        let bestContact = contacts.max { lhs, rhs in contactQualityScore(lhs) < contactQualityScore(rhs) } ?? contacts[0]

        mergedContact.givenName = preferredString(current: mergedContact.givenName, fallback: bestContact.givenName, contacts: contacts.map(\.givenName))
        mergedContact.middleName = preferredString(current: mergedContact.middleName, fallback: bestContact.middleName, contacts: contacts.map(\.middleName))
        mergedContact.familyName = preferredString(current: mergedContact.familyName, fallback: bestContact.familyName, contacts: contacts.map(\.familyName))
        mergedContact.nickname = preferredString(current: mergedContact.nickname, fallback: bestContact.nickname, contacts: contacts.map(\.nickname))
        mergedContact.organizationName = preferredString(current: mergedContact.organizationName, fallback: bestContact.organizationName, contacts: contacts.map(\.organizationName))
        mergedContact.jobTitle = preferredString(current: mergedContact.jobTitle, fallback: bestContact.jobTitle, contacts: contacts.map(\.jobTitle))
        mergedContact.departmentName = preferredString(current: mergedContact.departmentName, fallback: bestContact.departmentName, contacts: contacts.map(\.departmentName))
        mergedContact.birthday = mergedContact.birthday ?? bestContact.birthday ?? contacts.compactMap(\.birthday).first
        mergedContact.phoneNumbers = uniqueLabeledValues(contacts.flatMap(\.phoneNumbers), key: { labeledValue in
            "\(labeledValue.label ?? "")|\(normalizePhone(labeledValue.value.stringValue))"
        })
        mergedContact.emailAddresses = uniqueLabeledValues(contacts.flatMap(\.emailAddresses), key: { labeledValue in
            "\(labeledValue.label ?? "")|\(normalizeEmail(String(labeledValue.value)))"
        })
        mergedContact.postalAddresses = uniqueLabeledValues(contacts.flatMap(\.postalAddresses), key: { labeledValue in
            "\(labeledValue.label ?? "")|\(postalAddressText(labeledValue.value).normalizedContactMergeKey)"
        })
        mergedContact.dates = uniqueLabeledValues(contacts.flatMap(\.dates), key: { labeledValue in
            "\(labeledValue.label ?? "")|\(dateKey(labeledValue.value as DateComponents))"
        })
        mergedContact.urlAddresses = uniqueLabeledValues(contacts.flatMap(\.urlAddresses), key: { labeledValue in
            "\(labeledValue.label ?? "")|\(String(labeledValue.value).normalizedContactMergeKey)"
        })
        mergedContact.socialProfiles = uniqueLabeledValues(contacts.flatMap(\.socialProfiles), key: { labeledValue in
            let profile = labeledValue.value
            return "\(labeledValue.label ?? "")|\(profile.service.normalizedContactMergeKey)|\(profile.username.normalizedContactMergeKey)|\(profile.urlString.normalizedContactMergeKey)"
        })

        if mergedContact.imageData == nil {
            mergedContact.imageData = contacts.compactMap(\.imageData).first
        }

        if contacts.allSatisfy({ $0.isKeyAvailable(CNContactNoteKey) }) {
            let notes = contacts.map(\.note).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            let uniqueNotes = uniqueStrings(notes)
            if !uniqueNotes.isEmpty {
                mergedContact.note = uniqueNotes.joined(separator: "\n\n")
            }
        }
    }

    private static func contactQualityScore(_ contact: CNContact) -> Int {
        var score = 0
        if !contact.givenName.isEmpty || !contact.familyName.isEmpty { score += 24 }
        score += min(28, contact.phoneNumbers.count * 7)
        score += min(24, contact.emailAddresses.count * 6)
        if contact.imageDataAvailable { score += 10 }
        if !contact.organizationName.isEmpty { score += 7 }
        if !contact.jobTitle.isEmpty { score += 5 }
        score += min(12, (contact.postalAddresses.count + contact.urlAddresses.count + contact.socialProfiles.count) * 3)
        return score
    }

    private static func preferredString(current: String, fallback: String, contacts: [String]) -> String {
        if !current.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return current }
        if !fallback.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return fallback }
        return contacts.first { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } ?? ""
    }

    private static func uniqueLabeledValues<Value>(_ values: [CNLabeledValue<Value>], key: (CNLabeledValue<Value>) -> String) -> [CNLabeledValue<Value>] {
        var seen = Set<String>()
        var output: [CNLabeledValue<Value>] = []
        output.reserveCapacity(values.count)
        for value in values {
            let normalizedKey = key(value)
            guard !normalizedKey.isEmpty, !seen.contains(normalizedKey) else { continue }
            seen.insert(normalizedKey)
            output.append(value)
        }
        return output
    }

    private static func uniqueStrings(_ strings: [String]) -> [String] {
        var seen = Set<String>()
        var output: [String] = []
        for string in strings {
            let key = string.normalizedContactMergeKey
            guard !key.isEmpty, !seen.contains(key) else { continue }
            seen.insert(key)
            output.append(string)
        }
        return output
    }

    private static func postalAddressText(_ address: CNPostalAddress) -> String {
        [address.street, address.city, address.state, address.postalCode, address.country]
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
    }

    private static func dateKey(_ components: DateComponents) -> String {
        [components.year, components.month, components.day]
            .map { $0.map(String.init) ?? "" }
            .joined(separator: "-")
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
            CNContactDepartmentNameKey as CNKeyDescriptor,
            CNContactPhoneNumbersKey as CNKeyDescriptor,
            CNContactEmailAddressesKey as CNKeyDescriptor,
            CNContactPostalAddressesKey as CNKeyDescriptor,
            CNContactBirthdayKey as CNKeyDescriptor,
            CNContactDatesKey as CNKeyDescriptor,
            CNContactUrlAddressesKey as CNKeyDescriptor,
            CNContactSocialProfilesKey as CNKeyDescriptor,
            CNContactImageDataAvailableKey as CNKeyDescriptor,
            CNContactThumbnailImageDataKey as CNKeyDescriptor,
            CNContactImageDataKey as CNKeyDescriptor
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
            confidence: confidence,
            matchReason: reasonBadge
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
            firstName: contact.firstName,
            lastName: contact.lastName,
            nickname: contact.nickname,
            phoneNumber: contact.displayPhoneNumber,
            emailAddress: contact.displayEmailAddress,
            organization: contact.organizationDisplay,
            company: contact.organizationName.trimmedNil,
            jobTitle: contact.jobTitle.trimmedNil,
            department: contact.departmentName.trimmedNil,
            birthday: contact.birthdayText,
            contactPhotoAvailable: contact.hasAvatar,
            contactPhotoData: contact.thumbnailImageData,
            sourceAccount: contact.sourceAccount,
            detailFields: contact.detailFields,
            mergePreviewFields: contact.mergePreviewFields,
            detailSections: contact.detailSections,
            mergeSections: contact.mergeSections,
            conflictFields: contact.conflictFields,
            qualityScore: contact.qualityScore,
            isKeeper: isKeeper,
            isProtected: false,
            badges: Array(badges.prefix(5)),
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
            "\(count) Duplicate Contacts"
        case .similar:
            "\(count) Duplicate Contacts"
        case .incomplete:
            "\(count) Duplicate Contacts"
        case .empty:
            "\(count) Duplicate Contacts"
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

nonisolated struct ContactMergeOperationResult: Sendable {
    let mergedContactIdentifier: String
    let removedContactIdentifiers: Set<String>
}

nonisolated struct ContactDeleteOperationResult: Sendable {
    let deletedContactIdentifier: String
}

nonisolated enum ContactMutationError: LocalizedError, Sendable {
    case permissionDenied
    case notEnoughContacts
    case contactNotFound
    case fetchFailed(String)
    case saveFailed(String)
    case systemFailure

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            "Memory Cleaner AI needs Contacts access to merge or delete duplicate contacts."
        case .notEnoughContacts:
            "Select at least two contacts from the duplicate group before merging."
        case .contactNotFound:
            "This contact could not be found in your Contacts app."
        case .fetchFailed:
            "Memory Cleaner AI could not read the selected contacts."
        case .saveFailed:
            "Memory Cleaner AI could not save changes to your Contacts app."
        case .systemFailure:
            "The Contacts app could not complete this operation."
        }
    }

    var recoverySuggestion: String? {
        switch self {
        case .permissionDenied:
            "Open Settings and allow Contacts access, then try again."
        case .fetchFailed(let message), .saveFailed(let message):
            message.isEmpty ? "Please try again." : message
        default:
            "Your contacts were not changed. Please try again."
        }
    }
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
    let firstName: String?
    let lastName: String?
    let nickname: String?
    let normalizedName: String
    let phoneNumbers: [String]
    let emailAddresses: [String]
    let displayPhoneNumber: String?
    let displayEmailAddress: String?
    let organizationName: String
    let jobTitle: String
    let departmentName: String
    let birthdayText: String?
    let labeledPhoneNumbers: [ContactDetailField]
    let labeledEmailAddresses: [ContactDetailField]
    let labeledPostalAddresses: [ContactDetailField]
    let importantDates: [ContactDetailField]
    let websiteFields: [ContactDetailField]
    let socialProfileFields: [ContactDetailField]
    let hasAvatar: Bool
    let thumbnailImageData: Data?
    let sourceAccount: String?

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
        let birthdayText = ContactInfo.dateText(from: contact.birthday)

        self.identifier = contact.identifier
        self.displayName = displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Unnamed Contact" : displayName
        self.initials = ContactInfo.makeInitials(from: displayName.isEmpty ? fallbackName : displayName)
        self.firstName = contact.givenName.trimmedNil
        self.lastName = contact.familyName.trimmedNil
        self.nickname = contact.nickname.trimmedNil
        self.normalizedName = normalizedName
        self.phoneNumbers = Array(Set(normalizedPhones)).sorted()
        self.emailAddresses = Array(Set(normalizedEmails)).sorted()
        self.displayPhoneNumber = contact.phoneNumbers.first?.value.stringValue
        self.displayEmailAddress = contact.emailAddresses.first.map { String($0.value) }
        self.organizationName = contact.organizationName
        self.jobTitle = contact.jobTitle
        self.departmentName = contact.departmentName
        self.birthdayText = birthdayText
        self.labeledPhoneNumbers = ContactInfo.phoneFields(from: contact.phoneNumbers)
        self.labeledEmailAddresses = ContactInfo.emailFields(from: contact.emailAddresses)
        self.labeledPostalAddresses = ContactInfo.addressFields(from: contact.postalAddresses)
        self.importantDates = ContactInfo.dateFields(from: contact.dates)
        self.websiteFields = ContactInfo.websiteFields(from: contact.urlAddresses)
        self.socialProfileFields = ContactInfo.socialFields(from: contact.socialProfiles)
        self.hasAvatar = contact.imageDataAvailable
        self.thumbnailImageData = contact.thumbnailImageData ?? contact.imageData
        self.sourceAccount = nil
    }

    var isEmpty: Bool {
        normalizedName.isEmpty && phoneNumbers.isEmpty && emailAddresses.isEmpty && organizationName.isEmpty && jobTitle.isEmpty && labeledPostalAddresses.isEmpty
    }

    var isIncomplete: Bool {
        normalizedName.isEmpty || phoneNumbers.isEmpty || emailAddresses.isEmpty
    }

    var organizationDisplay: String? {
        if !organizationName.isEmpty && !jobTitle.isEmpty { return "\(jobTitle), \(organizationName)" }
        if !organizationName.isEmpty { return organizationName }
        if !jobTitle.isEmpty { return jobTitle }
        if !departmentName.isEmpty { return departmentName }
        return nil
    }

    var detailFields: [String] {
        var fields: [String] = []
        if !phoneNumbers.isEmpty { fields.append("\(phoneNumbers.count) phone") }
        if !emailAddresses.isEmpty { fields.append("\(emailAddresses.count) email") }
        if !organizationName.isEmpty { fields.append("Company") }
        if !jobTitle.isEmpty { fields.append("Job title") }
        if !departmentName.isEmpty { fields.append("Department") }
        if !labeledPostalAddresses.isEmpty { fields.append("\(labeledPostalAddresses.count) address") }
        if birthdayText != nil { fields.append("Birthday") }
        if !websiteFields.isEmpty { fields.append("\(websiteFields.count) website") }
        if !socialProfileFields.isEmpty { fields.append("\(socialProfileFields.count) social") }
        if hasAvatar { fields.append("Photo") }
        return fields
    }

    var mergePreviewFields: [String] {
        var fields: [String] = []
        fields.append("Name: \(displayName)")
        if let displayPhoneNumber { fields.append("Phone: \(displayPhoneNumber)") }
        if let displayEmailAddress { fields.append("Email: \(displayEmailAddress)") }
        if let organizationDisplay { fields.append("Work: \(organizationDisplay)") }
        if !labeledPostalAddresses.isEmpty { fields.append("Addresses: \(labeledPostalAddresses.count)") }
        if let birthdayText { fields.append("Birthday: \(birthdayText)") }
        if !websiteFields.isEmpty { fields.append("Websites: \(websiteFields.count)") }
        if !socialProfileFields.isEmpty { fields.append("Social profiles: \(socialProfileFields.count)") }
        return fields
    }

    var detailSections: [ContactDetailSection] {
        var sections: [ContactDetailSection] = []
        let nameFields = [
            firstName.map { ContactDetailField(label: "First Name", value: $0, iconName: "textformat") },
            lastName.map { ContactDetailField(label: "Last Name", value: $0, iconName: "textformat") },
            nickname.map { ContactDetailField(label: "Nickname", value: $0, iconName: "quote.bubble.fill") }
        ].compactMap { $0 }
        appendSection(title: "Name", iconName: "person.text.rectangle.fill", fields: nameFields, to: &sections)
        appendSection(title: "Phone Numbers", iconName: "phone.fill", fields: labeledPhoneNumbers, to: &sections)
        appendSection(title: "Email Addresses", iconName: "envelope.fill", fields: labeledEmailAddresses, to: &sections)
        appendSection(title: "Addresses", iconName: "mappin.and.ellipse", fields: labeledPostalAddresses, to: &sections)
        let workFields = [
            organizationName.trimmedNil.map { ContactDetailField(label: "Company", value: $0, iconName: "building.2.fill") },
            jobTitle.trimmedNil.map { ContactDetailField(label: "Job Title", value: $0, iconName: "briefcase.fill") },
            departmentName.trimmedNil.map { ContactDetailField(label: "Department", value: $0, iconName: "person.3.fill") }
        ].compactMap { $0 }
        appendSection(title: "Company / Job", iconName: "building.2.fill", fields: workFields, to: &sections)
        appendSection(title: "Birthday", iconName: "gift.fill", fields: birthdayText.map { [ContactDetailField(label: "Birthday", value: $0, iconName: "gift.fill")] } ?? [], to: &sections)
        appendSection(title: "Important Dates", iconName: "calendar.badge.clock", fields: importantDates, to: &sections)
        appendSection(title: "Websites", iconName: "link", fields: websiteFields, to: &sections)
        appendSection(title: "Social Profiles", iconName: "at", fields: socialProfileFields, to: &sections)
        appendSection(title: "Contact Photo", iconName: "person.crop.circle.fill", fields: hasAvatar ? [ContactDetailField(label: "Photo", value: "Available", iconName: "person.crop.circle.fill")] : [], to: &sections)
        appendSection(title: "Source", iconName: "tray.full.fill", fields: sourceAccount.map { [ContactDetailField(label: "Account", value: $0, iconName: "tray.full.fill")] } ?? [], to: &sections)
        return sections
    }

    var mergeSections: [ContactDetailSection] {
        detailSections.filter { $0.title != "Contact Photo" }
    }

    var conflictFields: [ContactDetailField] {
        [
            organizationName.trimmedNil.map { ContactDetailField(label: "Company", value: $0, iconName: "building.2.fill") },
            jobTitle.trimmedNil.map { ContactDetailField(label: "Job Title", value: $0, iconName: "briefcase.fill") },
            birthdayText.map { ContactDetailField(label: "Birthday", value: $0, iconName: "gift.fill") }
        ].compactMap { $0 }
    }

    var badges: [String] {
        var output: [String] = []
        output.append("Duplicate Contact")
        if normalizedName.isEmpty { output.append("Missing Name") }
        if phoneNumbers.isEmpty { output.append("Missing Phone") }
        if emailAddresses.isEmpty { output.append("Missing Email") }
        if hasAvatar { output.append("Photo") }
        if !organizationName.isEmpty { output.append("Company") }
        if !labeledPostalAddresses.isEmpty { output.append("Address") }
        return output
    }

    var qualityScore: Int {
        let nameScore = normalizedName.isEmpty ? 0 : 24
        let phoneScore = phoneNumbers.isEmpty ? 0 : min(24, 16 + (phoneNumbers.count * 4))
        let emailScore = emailAddresses.isEmpty ? 0 : min(22, 14 + (emailAddresses.count * 4))
        let avatarScore = hasAvatar ? 8 : 0
        let workScore = (!organizationName.isEmpty || !jobTitle.isEmpty || !departmentName.isEmpty) ? 8 : 0
        let addressScore = min(8, labeledPostalAddresses.count * 4)
        let extendedScore = min(6, (websiteFields.count + socialProfileFields.count) * 2) + (birthdayText == nil ? 0 : 3)
        return min(100, max(12, 22 + nameScore + phoneScore + emailScore + avatarScore + workScore + addressScore + extendedScore))
    }

    func hasMatchingContactSignal(with other: ContactInfo) -> Bool {
        if !phoneNumbers.isEmpty && !Set(phoneNumbers).isDisjoint(with: Set(other.phoneNumbers)) { return true }
        if !emailAddresses.isEmpty && !Set(emailAddresses).isDisjoint(with: Set(other.emailAddresses)) { return true }
        if !organizationName.isEmpty && organizationName.caseInsensitiveCompare(other.organizationName) == .orderedSame { return true }
        return false
    }

    private func appendSection(title: String, iconName: String, fields: [ContactDetailField], to sections: inout [ContactDetailSection]) {
        guard !fields.isEmpty else { return }
        sections.append(ContactDetailSection(title: title, iconName: iconName, fields: fields))
    }

    private static func phoneFields(from phoneNumbers: [CNLabeledValue<CNPhoneNumber>]) -> [ContactDetailField] {
        phoneNumbers.map { value in
            ContactDetailField(label: localizedLabel(value.label, fallback: "Phone"), value: value.value.stringValue, iconName: "phone.fill")
        }
    }

    private static func emailFields(from emailAddresses: [CNLabeledValue<NSString>]) -> [ContactDetailField] {
        emailAddresses.map { value in
            ContactDetailField(label: localizedLabel(value.label, fallback: "Email"), value: String(value.value), iconName: "envelope.fill")
        }
    }

    private static func addressFields(from addresses: [CNLabeledValue<CNPostalAddress>]) -> [ContactDetailField] {
        addresses.compactMap { value in
            let formatted = postalAddressText(value.value)
            guard !formatted.isEmpty else { return nil }
            return ContactDetailField(label: localizedLabel(value.label, fallback: "Address"), value: formatted, iconName: "mappin.and.ellipse")
        }
    }

    private static func dateFields(from dates: [CNLabeledValue<NSDateComponents>]) -> [ContactDetailField] {
        dates.compactMap { value in
            guard let text = dateText(from: value.value as DateComponents) else { return nil }
            return ContactDetailField(label: localizedLabel(value.label, fallback: "Date"), value: text, iconName: "calendar.badge.clock")
        }
    }

    private static func websiteFields(from urls: [CNLabeledValue<NSString>]) -> [ContactDetailField] {
        urls.map { value in
            ContactDetailField(label: localizedLabel(value.label, fallback: "Website"), value: String(value.value), iconName: "link")
        }
    }

    private static func socialFields(from profiles: [CNLabeledValue<CNSocialProfile>]) -> [ContactDetailField] {
        profiles.map { value in
            let service = value.value.service.trimmedNil ?? localizedLabel(value.label, fallback: "Social")
            let username = value.value.username.trimmedNil ?? value.value.urlString.trimmedNil ?? "Profile"
            return ContactDetailField(label: service, value: username, iconName: "at")
        }
    }

    private static func localizedLabel(_ label: String?, fallback: String) -> String {
        guard let label else { return fallback }
        let localized = CNLabeledValue<NSString>.localizedString(forLabel: label)
        return localized.trimmedNil ?? fallback
    }

    private static func postalAddressText(_ address: CNPostalAddress) -> String {
        [address.street, address.city, address.state, address.postalCode, address.country]
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
    }

    private static func dateText(from components: DateComponents?) -> String? {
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
                CharacterSet.alphanumerics.contains(scalar) ? String(scalar) : "-" }
            .joined()
    }

    var trimmedNil: String? {
        let value = trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    var normalizedContactMergeKey: String {
        folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .lowercased()
            .components(separatedBy: CharacterSet.whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}
