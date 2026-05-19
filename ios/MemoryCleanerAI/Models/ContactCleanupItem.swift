import Foundation

nonisolated struct ContactCleanupItem: Identifiable, Hashable, Sendable {
    let id: String
    let contactIdentifier: String
    let displayName: String
    let initials: String
    let firstName: String?
    let lastName: String?
    let nickname: String?
    let phoneNumber: String?
    let emailAddress: String?
    let organization: String?
    let company: String?
    let jobTitle: String?
    let department: String?
    let birthday: String?
    let contactPhotoAvailable: Bool
    let contactPhotoData: Data?
    let sourceAccount: String?
    let detailFields: [String]
    let mergePreviewFields: [String]
    let detailSections: [ContactDetailSection]
    let mergeSections: [ContactDetailSection]
    let conflictFields: [ContactDetailField]
    let qualityScore: Int
    let isKeeper: Bool
    let isProtected: Bool
    let badges: [String]
    let cleanupAction: String
}

nonisolated struct ContactDetailSection: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let iconName: String
    let fields: [ContactDetailField]

    init(title: String, iconName: String, fields: [ContactDetailField]) {
        self.id = title.stableContactSectionIdentifier
        self.title = title
        self.iconName = iconName
        self.fields = fields
    }
}

nonisolated struct ContactDetailField: Identifiable, Hashable, Sendable {
    let id: String
    let label: String
    let value: String
    let iconName: String

    init(label: String, value: String, iconName: String) {
        self.label = label
        self.value = value
        self.iconName = iconName
        self.id = "\(label)-\(value)-\(iconName)".stableContactSectionIdentifier
    }
}

nonisolated struct ContactMergePreview: Identifiable, Hashable, Sendable {
    let id: String
    let groupID: String
    let title: String
    let primaryName: String
    let primaryInitials: String
    let primaryPhotoData: Data?
    let contactCount: Int
    let selectedContactCount: Int
    let confidenceLabel: String
    let matchReason: String
    let mergedSections: [ContactDetailSection]
    let conflictSections: [ContactDetailSection]
    let sourceContacts: [ContactCleanupItem]

    var uniqueFieldCount: Int {
        mergedSections.reduce(0) { $0 + $1.fields.count }
    }

    var sourceContactCount: Int {
        sourceContacts.count
    }

    var sourceContactIdentifiers: Set<String> {
        Set(sourceContacts.map(\.contactIdentifier))
    }

    var hasConflicts: Bool {
        !conflictSections.isEmpty
    }

    static func make(for group: ContactCleanupGroup, selectedContactIDs: Set<String>? = nil) -> ContactMergePreview {
        let selectedContacts: [ContactCleanupItem]
        if let selectedContactIDs {
            selectedContacts = group.contacts.filter { selectedContactIDs.contains($0.id) }
        } else {
            selectedContacts = group.contacts
        }

        let contacts = selectedContacts.isEmpty ? group.contacts : selectedContacts
        let primary = contacts.first(where: \.isKeeper) ?? contacts.max { lhs, rhs in lhs.qualityScore < rhs.qualityScore } ?? contacts[0]
        let mergedSections = ContactMergePreview.mergedSections(from: contacts, primary: primary)
        let conflictSections = ContactMergePreview.conflictSections(from: contacts)

        return ContactMergePreview(
            id: "preview-\(group.id)-\(contacts.map(\.id).joined(separator: "-"))".stableContactSectionIdentifier,
            groupID: group.id,
            title: group.title,
            primaryName: primary.displayName,
            primaryInitials: primary.initials,
            primaryPhotoData: primary.contactPhotoData,
            contactCount: group.contacts.count,
            selectedContactCount: contacts.count,
            confidenceLabel: group.confidence.contactConfidenceLabel,
            matchReason: group.matchReason,
            mergedSections: mergedSections,
            conflictSections: conflictSections,
            sourceContacts: contacts
        )
    }

    private static func mergedSections(from contacts: [ContactCleanupItem], primary: ContactCleanupItem) -> [ContactDetailSection] {
        var sections: [ContactDetailSection] = []
        let nameFields = uniqueFields([
            ContactDetailField(label: "Primary Name", value: primary.displayName, iconName: "person.fill")
        ] + contacts.flatMap { contact in
            [
                contact.firstName.map { ContactDetailField(label: "First Name", value: $0, iconName: "textformat") },
                contact.lastName.map { ContactDetailField(label: "Last Name", value: $0, iconName: "textformat") },
                contact.nickname.map { ContactDetailField(label: "Nickname", value: $0, iconName: "quote.bubble.fill") }
            ].compactMap { $0 }
        })
        appendSection(title: "Name", iconName: "person.text.rectangle.fill", fields: nameFields, to: &sections)
        appendSection(title: "Phone Numbers", iconName: "phone.fill", fields: uniqueSectionFields(named: "Phone Numbers", from: contacts), to: &sections)
        appendSection(title: "Email Addresses", iconName: "envelope.fill", fields: uniqueSectionFields(named: "Email Addresses", from: contacts), to: &sections)
        appendSection(title: "Addresses", iconName: "mappin.and.ellipse", fields: uniqueSectionFields(named: "Addresses", from: contacts), to: &sections)

        let workFields = uniqueFields(contacts.flatMap { contact in
            [
                contact.company.map { ContactDetailField(label: "Company", value: $0, iconName: "building.2.fill") },
                contact.jobTitle.map { ContactDetailField(label: "Job Title", value: $0, iconName: "briefcase.fill") },
                contact.department.map { ContactDetailField(label: "Department", value: $0, iconName: "person.3.fill") }
            ].compactMap { $0 }
        })
        appendSection(title: "Company / Job", iconName: "building.2.fill", fields: workFields, to: &sections)

        let birthdayFields = uniqueFields(contacts.compactMap { contact in
            contact.birthday.map { ContactDetailField(label: "Birthday", value: $0, iconName: "gift.fill") }
        })
        appendSection(title: "Birthday", iconName: "gift.fill", fields: birthdayFields, to: &sections)
        appendSection(title: "Websites", iconName: "link", fields: uniqueSectionFields(named: "Websites", from: contacts), to: &sections)
        appendSection(title: "Social Profiles", iconName: "at", fields: uniqueSectionFields(named: "Social Profiles", from: contacts), to: &sections)
        appendSection(title: "Notes", iconName: "note.text", fields: uniqueSectionFields(named: "Notes", from: contacts), to: &sections)
        appendSection(title: "Sources", iconName: "tray.full.fill", fields: uniqueFields(contacts.compactMap { contact in
            contact.sourceAccount.map { ContactDetailField(label: "Source", value: $0, iconName: "tray.full.fill") }
        }), to: &sections)

        return sections
    }

    private static func conflictSections(from contacts: [ContactCleanupItem]) -> [ContactDetailSection] {
        var sections: [ContactDetailSection] = []
        appendConflict(title: "Choose Primary Company", iconName: "building.2.fill", label: "Company", values: contacts.compactMap(\.company), to: &sections)
        appendConflict(title: "Choose Primary Job Title", iconName: "briefcase.fill", label: "Job Title", values: contacts.compactMap(\.jobTitle), to: &sections)
        appendConflict(title: "Choose Primary Birthday", iconName: "gift.fill", label: "Birthday", values: contacts.compactMap(\.birthday), to: &sections)
        return sections
    }

    private static func uniqueSectionFields(named title: String, from contacts: [ContactCleanupItem]) -> [ContactDetailField] {
        uniqueFields(contacts.flatMap { contact in
            contact.mergeSections.first { $0.title == title }?.fields ?? []
        })
    }

    private static func appendSection(title: String, iconName: String, fields: [ContactDetailField], to sections: inout [ContactDetailSection]) {
        guard !fields.isEmpty else { return }
        sections.append(ContactDetailSection(title: title, iconName: iconName, fields: fields))
    }

    private static func appendConflict(title: String, iconName: String, label: String, values: [String], to sections: inout [ContactDetailSection]) {
        let uniqueValues = Array(NSOrderedSet(array: values.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty })).compactMap { $0 as? String }
        guard uniqueValues.count > 1 else { return }
        sections.append(
            ContactDetailSection(
                title: title,
                iconName: iconName,
                fields: uniqueValues.map { ContactDetailField(label: label, value: $0, iconName: iconName) }
            )
        )
    }

    private static func uniqueFields(_ fields: [ContactDetailField]) -> [ContactDetailField] {
        var seen = Set<String>()
        var output: [ContactDetailField] = []
        for field in fields {
            let key = "\(field.label.lowercased())|\(field.value.normalizedContactFieldValue)"
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            output.append(field)
        }
        return output
    }

    private static func uniqueContacts(_ contacts: [ContactCleanupItem]) -> [ContactCleanupItem] {
        var seen = Set<String>()
        var output: [ContactCleanupItem] = []
        for contact in contacts where !seen.contains(contact.id) {
            seen.insert(contact.id)
            output.append(contact)
        }
        return output
    }
}

nonisolated struct ContactBulkMergePreview: Identifiable, Hashable, Sendable {
    let id: String
    let previews: [ContactMergePreview]

    init(previews: [ContactMergePreview]) {
        self.previews = previews
        self.id = "bulk-\(previews.map(\.id).joined(separator: "-"))".stableContactSectionIdentifier
    }

    var groupCount: Int { previews.count }

    var sourceContactCount: Int {
        previews.reduce(0) { $0 + $1.sourceContactCount }
    }

    var uniqueFieldCount: Int {
        previews.reduce(0) { $0 + $1.uniqueFieldCount }
    }
}

nonisolated private extension String {
    var stableContactSectionIdentifier: String {
        unicodeScalars
            .map { scalar in CharacterSet.alphanumerics.contains(scalar) ? String(scalar) : "-" }
            .joined()
    }

    var normalizedContactFieldValue: String {
        folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()
            .components(separatedBy: CharacterSet.whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}

nonisolated private extension Double {
    var contactConfidenceLabel: String {
        if self >= 0.96 { return "High Match" }
        if self >= 0.90 { return "Strong Match" }
        if self >= 0.82 { return "Needs Review" }
        return "Manual Review"
    }
}
