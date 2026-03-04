import Foundation

enum StringMath {
    static func normalizeForMatching(_ value: String) -> String {
        let normalized = value.precomposedStringWithCompatibilityMapping.lowercased()
        let scalars = normalized.unicodeScalars.map { scalar -> Character in
            if CharacterSet.letters.contains(scalar) || CharacterSet.decimalDigits.contains(scalar) {
                return Character(scalar)
            }
            return " "
        }
        let compact = String(scalars)
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return compact
    }

    static func levenshteinDistance(_ lhs: String, _ rhs: String) -> Int {
        if lhs == rhs { return 0 }
        if lhs.isEmpty { return rhs.count }
        if rhs.isEmpty { return lhs.count }

        let left = Array(lhs)
        let right = Array(rhs)
        var previous = Array(0...right.count)
        var current = Array(repeating: 0, count: right.count + 1)

        for (i, lc) in left.enumerated() {
            current[0] = i + 1
            for (j, rc) in right.enumerated() {
                let substitution = previous[j] + (lc == rc ? 0 : 1)
                let insertion = current[j] + 1
                let deletion = previous[j + 1] + 1
                current[j + 1] = min(substitution, insertion, deletion)
            }
            swap(&previous, &current)
        }

        return previous[right.count]
    }

    static func similarity(_ lhs: String, _ rhs: String) -> Double {
        let a = normalizeForMatching(lhs)
        let b = normalizeForMatching(rhs)
        guard !a.isEmpty || !b.isEmpty else { return 1.0 }
        let maxLen = Double(max(a.count, b.count))
        if maxLen == 0 { return 1.0 }
        return max(0, 1.0 - (Double(levenshteinDistance(a, b)) / maxLen))
    }

    static func exactAliasMatch(input: String, aliases: [String]) -> Bool {
        let normalizedInput = normalizeForMatching(input)
        guard !normalizedInput.isEmpty else { return false }
        return aliases.contains(where: { normalizeForMatching($0) == normalizedInput })
    }
}
