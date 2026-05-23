import Foundation

extension Int {
    nonisolated var storageFormatted: String {
        guard self >= 1000 else { return "\(self) MB" }
        let value = Double(self) / 1000
        let fractionDigits = value >= 10 ? 0 : 1
        return value.formatted(.number.precision(.fractionLength(fractionDigits))) + " GB"
    }

    nonisolated var compactCountFormatted: String {
        self.formatted(.number.notation(.compactName))
    }
}
