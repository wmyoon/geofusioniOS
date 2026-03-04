import Foundation

final class ProgressStore {
    private let defaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() -> ProgressState {
        guard let data = defaults.data(forKey: AppConfig.progressStoreKey),
              let state = try? decoder.decode(ProgressState.self, from: data) else {
            return .empty
        }

        var hydrated = state
        for dimension in QuizDimension.allCases where hydrated.perDimension[dimension] == nil {
            hydrated.perDimension[dimension] = .empty
        }
        return hydrated
    }

    func save(_ state: ProgressState) {
        guard let data = try? encoder.encode(state) else { return }
        defaults.set(data, forKey: AppConfig.progressStoreKey)
    }

    func applyRound(
        state: ProgressState,
        questionResults: [(question: QuizQuestion, result: QuestionResult)]
    ) -> ProgressState {
        guard !questionResults.isEmpty else { return state }

        var updated = state
        let roundScore = questionResults.reduce(0) { $0 + $1.result.finalScore }

        updated.roundsPlayed += 1
        updated.totalQuestions += questionResults.count
        updated.bestRoundScore = max(updated.bestRoundScore, roundScore)

        for item in questionResults {
            var stats = updated.perDimension[item.question.dimension] ?? .empty
            stats.attempts += 1
            stats.totalScore += item.result.finalScore
            stats.bestScore = max(stats.bestScore, item.result.finalScore)
            updated.perDimension[item.question.dimension] = stats
        }

        let groupedByUnit = Dictionary(grouping: questionResults, by: { $0.question.unit.id })
        for (unitID, items) in groupedByUnit {
            let average = Int((Double(items.reduce(0) { $0 + $1.result.finalScore }) / Double(items.count)).rounded())
            var unitStats = updated.perUnit[unitID] ?? .empty
            unitStats.rounds += 1
            unitStats.totalScore += average
            unitStats.bestScore = max(unitStats.bestScore, average)
            unitStats.lastScore = average
            unitStats.lastPlayedAt = Date()
            updated.perUnit[unitID] = unitStats
        }

        for dimension in QuizDimension.allCases where updated.perDimension[dimension] == nil {
            updated.perDimension[dimension] = .empty
        }

        save(updated)
        return updated
    }
}
