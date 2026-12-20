import Foundation

enum DecimalInputParser {
    static func validatedAmount(from text: String, emptyIsZero: Bool = false) -> Decimal? {
        let input = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if input.isEmpty { return emptyIsZero ? .zero : nil }

        // The form accepts a decimal comma or point, never grouping separators.
        guard input.range(of: #"^-?(?:[0-9]+(?:[.,][0-9]{1,2})?|[.,][0-9]{1,2})$"#,
                          options: .regularExpression) != nil else { return nil }
        return Decimal(string: input.replacingOccurrences(of: ",", with: "."),
                       locale: Locale(identifier: "en_US_POSIX"))
    }

    static func decimal(from text: String) -> Decimal {
        validatedAmount(from: text) ?? .zero
    }

    static func sanitized(_ text: String) -> String {
        // Keep invalid pasted characters visible so validation never changes the amount silently.
        text
    }
}
