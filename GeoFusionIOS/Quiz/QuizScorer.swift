import Foundation

enum QuizScorer {
    private static let smallRegionIDs: Set<String> = ["CN-HK", "CN-MO", "PLW"]

    static func hint(for question: QuizQuestion) -> String {
        switch question.dimension {
        case .outline, .location, .chineseName:
            return "Region hint: \(question.unit.regionHint)"
        case .capital:
            let capital = question.unit.capitalPrimary
            let first = capital.first.map(String.init) ?? "?"
            let count = capital.count
            return "Starts with \"\(first)\", \(count) characters."
        case .population:
            return magnitudeHint(for: question.unit.population.value, label: "Population")
        case .area:
            return magnitudeHint(for: question.unit.areaKm2.value, label: "Area")
        }
    }

    static func score(
        question: QuizQuestion,
        guessText: String,
        guessedPoint: Point?,
        selectedOption: ChineseNameOption?,
        hintUsed: Bool
    ) -> QuestionResult {
        let unit = question.unit

        let rawResult: (Int, Bool, String, String, String?)

        switch question.dimension {
        case .outline:
            rawResult = scoreOutline(input: guessText, unit: unit)
        case .capital:
            rawResult = scoreCapital(input: guessText, unit: unit)
        case .population:
            rawResult = scoreNumeric(input: guessText, trueValue: unit.population.value, label: "population", answerLabel: NumberParser.formatLargeNumber(unit.population.value))
        case .area:
            rawResult = scoreNumeric(input: guessText, trueValue: unit.areaKm2.value, label: "area", answerLabel: String(format: "%.0f km²", unit.areaKm2.value))
        case .location:
            rawResult = scoreLocation(guess: guessedPoint, unit: unit)
        case .chineseName:
            rawResult = scoreChineseName(selectedOption: selectedOption, unit: unit)
        }

        let rawScore = rawResult.0
        let finalScore = max(0, rawScore - (hintUsed ? 15 : 0))

        return QuestionResult(
            dimension: question.dimension,
            rawScore: rawScore,
            finalScore: finalScore,
            hintUsed: hintUsed,
            isCorrect: rawResult.1,
            guessLabel: rawResult.2,
            answerLabel: rawResult.3,
            feedback: feedbackText(for: question.dimension, rawScore: rawScore, isCorrect: rawResult.1),
            detail: rawResult.4
        )
    }

    static func scoreRelative(guess: Double, truth: Double) -> Int {
        guard truth > 0 else { return 0 }
        let error = abs(guess - truth) / truth
        switch error {
        case ...0.10: return 100
        case ...0.25: return 75
        case ...0.40: return 50
        case ...0.50: return 30
        default: return 0
        }
    }

    private static func scoreOutline(input: String, unit: GeoUnitRecord) -> (Int, Bool, String, String, String?) {
        let aliases = unit.allNameAliases
        if StringMath.exactAliasMatch(input: input, aliases: aliases) {
            return (100, true, input, unit.name, nil)
        }

        let bestSimilarity = aliases.map { StringMath.similarity(input, $0) }.max() ?? 0
        if bestSimilarity >= 0.90 {
            return (70, false, input, unit.name, String(format: "Name similarity: %.2f", bestSimilarity))
        }
        if bestSimilarity >= 0.78 {
            return (40, false, input, unit.name, String(format: "Name similarity: %.2f", bestSimilarity))
        }

        return (0, false, input, unit.name, String(format: "Name similarity: %.2f", bestSimilarity))
    }

    private static func scoreCapital(input: String, unit: GeoUnitRecord) -> (Int, Bool, String, String, String?) {
        let aliases = unit.allCapitalAliases
        if StringMath.exactAliasMatch(input: input, aliases: aliases) {
            return (100, true, input, unit.capitalPrimary, nil)
        }

        let bestSimilarity = aliases.map { StringMath.similarity(input, $0) }.max() ?? 0
        if bestSimilarity >= 0.90 {
            return (80, false, input, unit.capitalPrimary, String(format: "Capital similarity: %.2f", bestSimilarity))
        }
        if bestSimilarity >= 0.78 {
            return (50, false, input, unit.capitalPrimary, String(format: "Capital similarity: %.2f", bestSimilarity))
        }

        return (0, false, input, unit.capitalPrimary, String(format: "Capital similarity: %.2f", bestSimilarity))
    }

    private static func scoreNumeric(input: String, trueValue: Double, label: String, answerLabel: String) -> (Int, Bool, String, String, String?) {
        guard let guess = NumberParser.parseHumanNumber(input), guess.isFinite, guess >= 0 else {
            return (0, false, input, answerLabel, "Could not parse \(label) answer")
        }
        let raw = scoreRelative(guess: guess, truth: trueValue)
        let isCorrect = raw >= 75
        let error = abs(guess - trueValue) / trueValue
        return (raw, isCorrect, String(format: "%.3g", guess), answerLabel, String(format: "Relative error: %.2f%%", error * 100))
    }

    private static func scoreLocation(guess: Point?, unit: GeoUnitRecord) -> (Int, Bool, String, String, String?) {
        guard let guess else {
            return (0, false, "No point", "(\(unit.centroid.lat), \(unit.centroid.lng))", "No location selected")
        }

        if GeometryMath.pointInGeometry(guess, geometry: unit.geometry) {
            return (100, true, format(point: guess), format(point: unit.centroid), "Inside target boundary")
        }

        let d = GeometryMath.distanceToGeometryKm(point: guess, geometry: unit.geometry)
        let fullCredit = smallRegionIDs.contains(unit.id) || smallRegionIDs.contains(unit.code) ? 60.0 : 40.0
        let value = 1 - (d - fullCredit) / (250 - fullCredit)
        let raw = Int((max(0, min(1, value)) * 100).rounded())
        let isCorrect = raw >= 60
        let centroidDistance = GeometryMath.centroidDistanceKm(from: guess, to: unit.centroid)

        return (
            raw,
            isCorrect,
            format(point: guess),
            format(point: unit.centroid),
            String(format: "Boundary distance: %.1f km, centroid distance: %.1f km", d, centroidDistance)
        )
    }

    private static func scoreChineseName(selectedOption: ChineseNameOption?, unit: GeoUnitRecord) -> (Int, Bool, String, String, String?) {
        guard let selectedOption else {
            return (0, false, "No selection", unit.name, nil)
        }
        let correct = selectedOption.isCorrect
        return (correct ? 100 : 0, correct, selectedOption.label, unit.name, nil)
    }

    private static func feedbackText(for dimension: QuizDimension, rawScore: Int, isCorrect: Bool) -> String {
        if isCorrect {
            return "Correct \(dimension.displayName.lowercased()) response."
        }
        if rawScore > 0 {
            return "Partially correct \(dimension.displayName.lowercased()) response."
        }
        return "Incorrect \(dimension.displayName.lowercased()) response."
    }

    private static func magnitudeHint(for value: Double, label: String) -> String {
        guard value > 0 else {
            return "\(label) magnitude unavailable"
        }
        let power = floor(log10(value))
        let lower = pow(10, power)
        let upper = pow(10, power + 1)
        return "\(label) is between \(NumberParser.formatLargeNumber(lower)) and \(NumberParser.formatLargeNumber(upper))."
    }

    private static func format(point: Point) -> String {
        String(format: "%.3f, %.3f", point.lat, point.lng)
    }
}
