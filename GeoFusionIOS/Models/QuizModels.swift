import Foundation

struct ChineseNameOption: Identifiable, Hashable {
    let id = UUID()
    let label: String
    let isCorrect: Bool
}

struct QuizQuestion: Identifiable, Hashable {
    let id = UUID()
    let dimension: QuizDimension
    let unit: GeoUnitRecord
    let chineseNameOptions: [ChineseNameOption]
}

struct QuizRound {
    let scope: GeoScope
    let seed: Int
    let questions: [QuizQuestion]
}

struct ActiveQuestionState {
    var textAnswer: String = ""
    var guessedPoint: Point?
    var selectedOption: ChineseNameOption?
    var hintUsed: Bool = false
    var hintText: String?
    var validationError: String?
    var result: QuestionResult?

    var isSubmitted: Bool { result != nil }
}
