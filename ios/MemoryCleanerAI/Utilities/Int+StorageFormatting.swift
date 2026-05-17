import Foundation

extension Int {
    var storageFormatted: String {
        guard self >= 1000 else { return "\(self) MB" }
        let value = Double(self) / 1000
        let fractionDigits = value >= 10 ? 0 : 1
        return value.formatted(.number.precision(.fractionLength(fractionDigits))) + " GB"
    }

    var compactCountFormatted: String {
        self.formatted(.number.notation(.compactName))
    }
}
