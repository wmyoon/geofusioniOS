import Foundation

enum NumberParser {
    static func parseHumanNumber(_ input: String) -> Double? {
        var text = input.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        let removableTokens = [
            "people", "person", "km2", "km^2", "sqkm", "sq.km", "平方公里", "平方米"
        ]
        for token in removableTokens {
            text = text.replacingOccurrences(of: token, with: "")
        }

        text = text.replacingOccurrences(of: ",", with: "")
        text = text.replacingOccurrences(of: " ", with: "")

        let multiplierBySuffix: [String: Double] = [
            "k": 1_000,
            "m": 1_000_000,
            "b": 1_000_000_000,
            "thousand": 1_000,
            "million": 1_000_000,
            "billion": 1_000_000_000,
            "万": 10_000,
            "亿": 100_000_000
        ]

        if let number = Double(text) {
            return number
        }

        let words = ["thousand", "million", "billion"]
        for word in words {
            if text.hasSuffix(word) {
                let baseText = String(text.dropLast(word.count))
                guard let base = Double(baseText), let multiplier = multiplierBySuffix[word] else { return nil }
                return base * multiplier
            }
        }

        let shortSuffixes = ["k", "m", "b", "万", "亿"]
        for suffix in shortSuffixes {
            if text.hasSuffix(suffix) {
                let baseText = String(text.dropLast(suffix.count))
                guard let base = Double(baseText), let multiplier = multiplierBySuffix[suffix] else { return nil }
                return base * multiplier
            }
        }

        if text.contains("e") {
            return Double(text)
        }

        return nil
    }

    static func formatLargeNumber(_ value: Double) -> String {
        if value >= 1_000_000_000 {
            return String(format: "%.2fB", value / 1_000_000_000)
        }
        if value >= 1_000_000 {
            return String(format: "%.2fM", value / 1_000_000)
        }
        if value >= 1_000 {
            return String(format: "%.2fK", value / 1_000)
        }
        return String(format: "%.0f", value)
    }
}
